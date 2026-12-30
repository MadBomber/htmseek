#!/usr/bin/env ruby
# frozen_string_literal: true

# Makes vendor/javascript: every JavaScript library of others that a page of HTMseek loads, as modules that ask the
# net for nothing, and the licence of each package that is in them.
#
#   ruby vendor/npm/build.rb          build
#   ruby vendor/npm/build.rb audit    ask npm for advisories against the lock file (bin/rails htmseek:javascript:audit)
#
# package.json names the libraries, each in one exact version; package-lock.json locks all they need, with a hash of
# each. entries/ has one file for each module a page may import: its name is the name of the pin in config/importmap.rb,
# and what it exports is what the pages get. The entries of one folder there are built together: what two of them
# share is written once, as chunk-….digested.js, which they import by themselves. The folders share nothing, so that
# a page that loads one does not fetch what only the other needs. built.json says what was built from what:
# test/htmseek/javascript_libraries_test.rb compares it with the files, so nothing here is changed by hand.
# docs/running/libraries.md says how a library is updated.
#
# It needs node and npm, and the net; the application needs neither.
require "json"
require "fileutils"
require "digest"
require "tmpdir"
require "zlib"

module ThirdPartyJavascript
  HERE     = __dir__
  OUT      = File.expand_path("../javascript", HERE)
  BUILT    = File.join(HERE, "built.json")
  LICENCES = "LICENSES.txt"
  PACKAGE  = %r{\A(node_modules/(?:.*/node_modules/)?(?:@[^/]+/)?[^/]+)/}
  LICENCE  = /\A(licen[sc]e|copying)/i
  ESBUILD  = %w[--bundle --splitting --format=esm --minify --target=es2022 --legal-comments=none --log-level=warning
                --entry-names=[name] --chunk-names=chunk-[hash].digested].freeze

  module_function

  # @param command [Array<String>]
  # @param chdir [String]
  # @return [nil]
  # @raise [RuntimeError] when it fails
  def run(*command, chdir: HERE)
    system(*command, chdir:, exception: true)
    nil
  end

  # @param here [String]
  # @return [Array<String>] what the built files are made from, as paths below here: a change of one asks for a build
  def sources(here = HERE) = [ "package.json", "package-lock.json", *groups(here).values.flatten ]

  # @param here [String]
  # @return [Hash{String => Array<String>}] the entries of each folder of entries/, as paths below here
  def groups(here = HERE) = Dir.glob("entries/*/*.js", base: here).sort.group_by { File.basename(File.dirname(it)) }

  # @param meta [Hash] esbuild's metafile
  # @return [Hash{String => Array<String>}] for each built file the folders of the packages that have bytes in it
  def contents(meta)
    files = meta.fetch("outputs").map do |path, said|
      [ File.basename(path), said.fetch("inputs").filter_map { |from, part| from[PACKAGE, 1] if part["bytesInOutput"].positive? }.uniq.sort ]
    end
    files.sort.to_h
  end

  # @param all [Array<Hash{String => Array<String>}>] see #contents, of each group
  # @return [Hash{String => Array<String>}] of all groups, by the name of the file
  def merged(all) = all.reduce({}) { |sum, more| sum.merge(more) { |_, one, other| (one | other).sort } }.sort.to_h

  # @param folder [String] a package's folder, as the lock file names it: "node_modules/three"
  # @param here [String]
  # @return [Hash] folder:, name:, version:, licence:, text:
  def about(folder, here: HERE)
    said = JSON.parse(File.read(File.join(here, folder, "package.json")))
    file = Dir.children(File.join(here, folder)).sort.find { LICENCE.match?(it) }
    { folder:, name: said["name"], version: said["version"], licence: said["license"].to_s,
      text: file ? File.read(File.join(here, folder, file)).strip : "" }
  end

  # @param all [Array<Hash>] see #about
  # @return [Array<Hash>] by name and version, each once
  def sorted(all) = all.uniq { it.values_at(:name, :version) }.sort_by { it.values_at(:name, :version) }

  # @param all [Array<Hash>]
  # @return [String] "three 0.188.0, …"
  def named(all) = sorted(all).map { "#{it[:name]} #{it[:version]}" }.join(", ")

  # @param file [String] a built file
  # @param all [Array<Hash>] the packages in it
  # @return [String] what stands at its top
  def banner(file, all)
    "// #{file}: #{all.empty? ? "only what it imports" : named(all)}. Made by vendor/npm/build.rb from vendor/npm/package-lock.json; not to be changed by hand. The licences are in #{LICENCES}"
  end

  # @param files [Hash{String => Array<Hash>}] the packages in each built file
  # @return [String] the file of licences
  def licences(files)
    all   = sorted(files.values.flatten)
    parts = all.map { "#{'=' * 78}\n#{it[:name]} #{it[:version]}\nLicence: #{it[:licence]}\n#{'=' * 78}\n\n#{it[:text]}\n" }
    lines = all.map { "#{it[:name]} #{it[:version]} (#{it[:licence]})" }
    "The packages in the files of this folder, which vendor/npm/build.rb made, and the licence of each.\n\n" \
      "#{files.map { |file, its| "#{file}: #{named(its)}" }.join("\n")}\n\n#{lines.join("\n")}\n\n#{parts.join("\n")}"
  end

  # @param folder [String]
  # @param names [Array<String>] files in it
  # @return [Hash{String => String}] the sha256 of each
  def sums(folder, names) = names.sort.to_h { [ it, Digest::SHA256.file(File.join(folder, it)).hexdigest ] }

  # @param here [String]
  # @param out [String]
  # @param files [Array<String>] the built files
  # @return [Hash] what built.json says: from what, and what
  def built(files, here: HERE, out: OUT) = { "from" => sums(here, sources(here)), "files" => sums(out, files) }

  # Takes away what the last build made, so that a chunk nobody imports any more does not stay.
  # @param out [String]
  # @param record [String] built.json
  # @return [Array<String>] the names that were there
  def clear(out: OUT, record: BUILT)
    names = File.exist?(record) ? JSON.parse(File.read(record)).fetch("files").keys : []
    names.select { File.basename(it) == it }.each { FileUtils.rm_f(File.join(out, it)) }
  end

  # @param folder [String]
  # @param names [Array<String>]
  # @return [String] a line for each file: its bytes, and its bytes when gzipped
  def sizes(folder, names)
    names.sort.map { |name| File.binread(File.join(folder, name)).then { format("%9d %8d  %s", it.bytesize, Zlib.gzip(it, level: 9).bytesize, name) } }.join("\n")
  end

  # Runs npm, and esbuild for each group of entries: the modules, as esbuild leaves them, are in the folder afterwards.
  # @param folder [String]
  # @return [Array<Hash>] esbuild's metafile of each group
  def bundle(folder)
    meta = File.join(folder, "meta.json")
    run("npm", "ci", "--ignore-scripts", "--no-audit", "--no-fund")
    groups.values.map do |entries|
      run("node_modules/.bin/esbuild", *entries, *ESBUILD, "--metafile=#{meta}", "--outdir=#{folder}")
      JSON.parse(File.read(meta)).tap { FileUtils.rm_f(meta) }
    end
  end

  # @param from [String] the folder esbuild wrote to
  # @param files [Hash{String => Array<Hash>}] the packages in each built file
  # @param out [String]
  # @return [Array<String>] the names of what was written
  def write(from, files, out: OUT)
    FileUtils.mkdir_p(out)
    files.each { |file, its| File.write(File.join(out, file), "#{banner(file, its)}\n#{File.read(File.join(from, file))}") }
    File.write(File.join(out, LICENCES), licences(files))
    [ *files.keys, LICENCES ]
  end

  # @return [nil]
  def build
    Dir.mktmpdir do |folder|
      files = merged(bundle(folder).map { contents(it) }).transform_values { |folders| folders.map { about(it) } }
      clear
      names = write(folder, files)
      File.write(BUILT, "#{JSON.pretty_generate(built(names))}\n")
      $stdout.puts "    bytes  gzipped\n#{sizes(OUT, names)}\n\n#{names.size} files in #{OUT}, their sha256 in #{BUILT}"
    end
  end

  # Fails when npm knows an advisory against a package of the lock file. Asks the net.
  # @return [nil]
  # @raise [RuntimeError] on a finding
  def audit = run("npm", "audit", "--package-lock-only")
end

if $PROGRAM_NAME == __FILE__
  ARGV.first == "audit" ? ThirdPartyJavascript.audit : ThirdPartyJavascript.build
end
