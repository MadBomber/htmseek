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
# a page that loads one does not fetch what only the other needs. LICENSES.txt has the licence of every package that
# esbuild read, of those that another package has inside its own file (INLINED), and the notices in the comments of
# the sources, which the built files do not keep. built.json says what was built from what, this script included:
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
  COMMENT  = %r{/\*.*?\*/|(?:^[ \t]*//[^\n]*(?:\n|\z))+}m
  NOTICE   = /copyright|\(c\)\s*\d{4}|@license/i
  # Packages that another package has inside its own file, where esbuild sees only the other package: what tells that
  # it is there, which version it is and where its licence is. A package whose package.json names a dependency that
  # esbuild read no file of, for the files that are built together, is the sign of one: the build stops at a
  # dependency that is neither here nor in ABSENT.
  # vega-embed 8.0.2 has semver's code of 7.8.6 (it trims the blanks of a comparator in a function of its own, which
  # no earlier version has; the lock file has 7.8.6 too) and the code of fast-json-patch 3.1.1, which 3.1.2 has
  # unchanged: all its lines are in the file, and those that 3.1.3 added (ownValue) are not. The lock file has 3.1.1.
  INLINED  = [
    { within: "vega-embed", sign: "JSON-Patch", name: "fast-json-patch", version: "3.1.1", licence: "MIT", from: "node_modules/fast-json-patch/LICENSE.txt" },
    { within: "vega-embed", sign: "SEMVER_SPEC_VERSION", name: "semver", version: "7.8.6", licence: "ISC", from: "node_modules/semver/LICENSE" },
    # d3-delaunay 6.0.6 has delaunator inside (its class is that of 5.1.0, line for line) and with it what delaunator
    # needs, robust-predicates (3.0.3 was the newest when d3-delaunay 6.0.6 was made, as it is in the lock file).
    { within: "d3-delaunay", sign: "Expected coords to contain numbers.", name: "delaunator", version: "5.1.0", licence: "ISC", from: "node_modules/delaunator/LICENSE" },
    { within: "d3-delaunay", sign: "134217729", name: "robust-predicates", version: "3.0.3", licence: "Unlicense", from: "node_modules/robust-predicates/LICENSE" },
    # d3-array 3.2.5 has the two classes of internmap inside, the same lines as in 2.0.3, which the lock file has.
    # The older d3-array that vega-selections brings imports internmap instead, so Vega's file has it both ways.
    { within: "d3-array", sign: "_intern", name: "internmap", version: "2.0.3", licence: "ISC", from: "node_modules/internmap/LICENSE" }
  ].freeze
  # Dependencies that a package names and that are in no built file, and why
  ABSENT   = {
    "vega-typings" => "types only", "@types/estree" => "types only",
    "yargs" => "the command line of vega-lite", "commander" => "the command lines of d3-dsv, d3-geo-projection and topojson-client",
    "iconv-lite" => "the command line of d3-dsv", "rw" => "the command line of d3-dsv",
    "tslib" => "vega-lite and vega-embed name it and import nothing of it"
  }.freeze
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
  def sources(here = HERE) = [ "build.rb", "package.json", "package-lock.json", *groups(here).values.flatten ]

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

  # @param metas [Array<Hash>] esbuild's metafiles
  # @return [Hash{String => Array<String>}] for each package's folder its files that have bytes in a built file
  def inputs(metas)
    paths = metas.flat_map { |meta| meta.fetch("outputs").values.flat_map { |said| said.fetch("inputs").select { |_, part| part["bytesInOutput"].positive? }.keys } }
    paths.uniq.sort.select { PACKAGE.match?(it) }.group_by { it[PACKAGE, 1] }
  end

  # The comments of a script that name a copyright or a licence, which the built files do not keep: what a package took
  # from elsewhere says so there and often nowhere else.
  # @param code [String]
  # @return [Array<String>] each without the signs of a comment
  def notices(code)
    found = code.scan(COMMENT).select { NOTICE.match?(it) }
    found.map { |comment| comment.gsub(%r{\A/\*+!?|\*/\z}, "").lines.map { it.sub(%r{\A[ \t]*(?://+|\*(?!/))?[ \t]?}, "").rstrip }.join("\n").strip }.uniq
  end

  # @param folder [String] a package's folder, as the lock file names it: "node_modules/three"
  # @param files [Array<String>] its files that are in a built file
  # @param here [String]
  # @return [Hash] folder:, name:, version:, licence:, text:, notices:
  def about(folder, files = [], here: HERE)
    said = JSON.parse(File.read(File.join(here, folder, "package.json")))
    file = Dir.children(File.join(here, folder)).sort.find { LICENCE.match?(it) }
    { folder:, name: said["name"], version: said["version"], licence: said["license"].to_s,
      text: file ? File.read(File.join(here, folder, file)).strip : "",
      notices: files.flat_map { notices(File.read(File.join(here, it))) }.uniq, needs: said.fetch("dependencies", {}).keys }
  end

  # @param meta [Hash] esbuild's metafile of one group
  # @return [Array<String>] the names of the packages esbuild read a file of for this group, kept or not: a package
  #   that another imports and uses nothing of is among them, one that another has inside its own file is not
  def read(meta) = meta.fetch("inputs").keys.filter_map { it[PACKAGE, 1] }.uniq.map { it.split("node_modules/").last }.sort

  # @param all [Array<Hash>] every package in the built files of one group, see #about and #inlined
  # @param read [Array<String>] see #read
  # @param absent [Hash] see ABSENT
  # @return [Array<String>] "package needs dependency" for each dependency that is not in these files, that esbuild
  #   did not read for them either, and that nobody explains
  def unexplained(all, read: [], absent: ABSENT)
    there = all.map { it[:name] } | read
    all.flat_map { |one| one[:needs].to_a.reject { there.include?(it) || absent.key?(it) }.map { "#{one[:name]} #{one[:version]} needs #{it}" } }.uniq.sort
  end

  # @param code [String] a built file
  # @param its [Array<Hash>] the packages esbuild found in it
  # @param list [Array<Hash>] see INLINED
  # @param here [String]
  # @return [Array<Hash>] like #about, the packages that those have inside them and that are in this file
  def inlined(code, its, list: INLINED, here: HERE)
    there = list.select { |one| its.any? { it[:name] == one[:within] } && code.include?(one[:sign]) }
    there.map do |one|
      needs = JSON.parse(File.read(File.join(here, File.dirname(one[:from]), "package.json"))).fetch("dependencies", {}).keys
      one.slice(:name, :version, :licence, :within).merge(text: File.read(File.join(here, one[:from])).strip, notices: [], needs:)
    end
  end

  # @param one [Hash] see #about
  # @return [String] its part of the file of licences
  def part(one)
    inside  = one[:within] ? "Inside the file of #{one[:within]}, which brings it built in.\n\n" : ""
    notices = one[:notices].to_a.empty? ? "" : "\n\nIn the files of #{one[:name]} that were built in:\n\n#{one[:notices].join("\n\n")}"
    "#{'=' * 78}\n#{one[:name]} #{one[:version]}\nLicence: #{one[:licence]}\n#{'=' * 78}\n\n#{inside}#{one[:text]}#{notices}\n"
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
    parts = all.map { part(it) }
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
      metas = bundle(folder)
      used  = inputs(metas)
      files = merged(metas.map { contents(it) }).to_h do |file, folders|
        its = folders.map { about(it, used.fetch(it)) }
        [ file, its + inlined(File.read(File.join(folder, file)), its) ]
      end
      metas.flat_map { unexplained(files.values_at(*contents(it).keys).flatten, read: read(it)) }.uniq
           .then { raise "In no built file of its group, and neither in INLINED nor in ABSENT: #{it.join('; ')}" if it.any? }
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
