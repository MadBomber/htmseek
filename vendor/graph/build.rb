#!/usr/bin/env ruby
# frozen_string_literal: true

# Makes vendor/javascript/3d-force-graph.js: 3d-force-graph with three.js and everything else it needs, as one
# module that asks the net for nothing, and beside it the licence of each package that is in it.
#
#   ruby vendor/graph/build.rb
#
# The versions are those of package.json and package-lock.json here. For another version: change package.json,
# run `npm install --package-lock-only` in this folder, run this, and change the version in config/importmap.rb.
# It needs node and npm, and the net; the application needs neither.
require "json"
require "fileutils"

module GraphLibrary
  HERE     = __dir__
  OUT      = File.expand_path("../javascript", HERE)
  BUNDLE   = File.join(OUT, "3d-force-graph.js")
  LICENCES = File.join(OUT, "3d-force-graph.LICENSES.txt")
  PACKAGE  = %r{node_modules/((?:@[^/]+/)?[^/]+)/}
  LICENCE  = /\A(licen[sc]e|copying)/i

  module_function

  # @param command [Array<String>]
  # @return [nil]
  # @raise [RuntimeError] when it fails
  def run(*command)
    system(*command, chdir: HERE, exception: true)
    nil
  end

  # @param meta [Hash] esbuild's metafile
  # @return [Array<String>] the packages that have bytes in the bundle, by name
  def packages(meta)
    inputs = meta.fetch("outputs").values.flat_map { it.fetch("inputs").to_a }
    inputs.filter_map { |path, said| path[PACKAGE, 1] if said["bytesInOutput"].positive? }.uniq.sort
  end

  # @param name [String] a package under node_modules
  # @param root [String]
  # @return [Hash] name:, version:, licence:, text:
  def about(name, root: File.join(HERE, "node_modules"))
    folder = File.join(root, name)
    said   = JSON.parse(File.read(File.join(folder, "package.json")))
    file   = Dir.children(folder).sort.find { LICENCE.match?(it) }
    { name:, version: said["version"], licence: said["license"].to_s, text: file ? File.read(File.join(folder, file)).strip : "" }
  end

  # @param all [Array<Hash>] see #about
  # @return [String] one line for each package
  def summary(all) = all.map { "#{it[:name]} #{it[:version]} (#{it[:licence]})" }.join("\n")

  # @param all [Array<Hash>]
  # @return [String] the file of licences
  def licences(all)
    parts = all.map { "#{'=' * 78}\n#{it[:name]} #{it[:version]}\nLicence: #{it[:licence]}\n#{'=' * 78}\n\n#{it[:text]}\n" }
    "The packages in 3d-force-graph.js, made by vendor/graph/build.rb, and the licence of each.\n\n#{summary(all)}\n\n#{parts.join("\n")}"
  end

  # @param all [Array<Hash>]
  # @return [String] what stands at the top of the bundle
  def banner(all)
    named = all.to_h { [ it[:name], it[:version] ] }
    "// 3d-force-graph #{named['3d-force-graph']} with three #{named['three']} and #{all.size - 2} more packages, as one module. " \
      "Made by vendor/graph/build.rb; the licences are in 3d-force-graph.LICENSES.txt"
  end

  # @return [nil]
  def build
    meta = File.join(HERE, "meta.json")
    run("npm", "ci", "--no-audit", "--no-fund")
    run("node_modules/.bin/esbuild", "entry.js", "--bundle", "--format=esm", "--minify", "--target=es2022",
        "--legal-comments=none", "--log-level=warning", "--metafile=#{meta}", "--outfile=#{BUNDLE}")
    all = packages(JSON.parse(File.read(meta))).map { about(it) }
    File.write(BUNDLE, "#{banner(all)}\n#{File.read(BUNDLE)}")
    File.write(LICENCES, licences(all))
    FileUtils.rm_f(meta)
    $stdout.puts "#{summary(all)}\n\n#{File.size(BUNDLE)} bytes in #{BUNDLE}"
  end
end

GraphLibrary.build if $PROGRAM_NAME == __FILE__
