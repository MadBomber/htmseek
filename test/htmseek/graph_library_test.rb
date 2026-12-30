# frozen_string_literal: true

require "test_helper"
require Rails.root.join("vendor/graph/build").to_s

# The library that draws the Graph tab is in this repository, one named version of it, with the licences of all that
# is in it; the page that draws asks for it by name, when it draws, and nobody else is asked for anything.
class GraphLibraryTest < ActionDispatch::IntegrationTest
  NAME     = "3d-force-graph"
  BUNDLE   = Rails.root.join("vendor/javascript/3d-force-graph.js")
  LICENCES = Rails.root.join("vendor/javascript/3d-force-graph.LICENSES.txt")
  WANTED   = JSON.parse(Rails.root.join("vendor/graph/package.json").read).fetch("dependencies")
  LOCKED   = JSON.parse(Rails.root.join("vendor/graph/package-lock.json").read).fetch("packages")

  # A piece of esbuild's metafile, as GraphLibrary.packages reads it
  META = { "outputs" => { "out.js" => { "inputs" => {
    "node_modules/three/build/three.core.js" => { "bytesInOutput" => 9 }, "node_modules/three/build/three.module.js" => { "bytesInOutput" => 5 },
    "node_modules/@babel/runtime/helpers/esm/extends.js" => { "bytesInOutput" => 3 }, "node_modules/unused/index.js" => { "bytesInOutput" => 0 },
    "entry.js" => { "bytesInOutput" => 1 }
  } } } }.freeze

  def banner = BUNDLE.open(&:gets)

  test "the library is pinned by name, in the version that was built, and is not fetched before it is needed" do
    pin = Rails.application.importmap.packages.fetch(NAME)

    assert_equal [ "3d-force-graph.js", false ], [ pin.path, pin.preload ]
    assert_includes Rails.root.join("config/importmap.rb").read, %(pin "#{NAME}", to: "3d-force-graph.js", preload: false # @#{WANTED.fetch(NAME)})
  end

  test "the versions are named exactly, and the file says which ones it is made of" do
    assert WANTED.values.all? { it.match?(/\A\d+\.\d+\.\d+\z/) }, "no range: #{WANTED}"
    assert_equal WANTED.fetch(NAME), LOCKED.fetch("node_modules/#{NAME}").fetch("version")
    assert_match(/\A\/\/ 3d-force-graph #{Regexp.escape(WANTED.fetch(NAME))} with three #{Regexp.escape(WANTED.fetch("three"))} and \d+ more packages/, banner)
  end

  test "the file is whole: it asks nobody for another script" do
    code = BUNDLE.read

    assert_operator code.bytesize, :>, 1_000_000
    assert_no_match(/\bfrom\s*["']https?:|\bimport\s*\(\s*["']https?:|\bimportScripts\s*\(/, code)
    assert_match(/\bexport\s*\{[^}]*\bas default\b/, code)
    %w[BoxGeometry Mesh MeshLambertMaterial OctahedronGeometry SphereGeometry TorusGeometry].each { assert_match(/\bas #{it}\b/, code) }
  end

  test "every package in it has its licence beside it, in the version that is in it" do
    text  = LICENCES.read
    named = text.scan(/^={78}\n(\S+) (\S+)\nLicence: ([^\n]*)\n={78}\n\n(.*?)(?=\n={78}\n|\z)/m)

    assert_equal banner[/and (\d+) more packages/, 1].to_i + 2, named.size
    assert_empty named.select { |_, _, licence, words| licence.empty? || words.strip.size < 200 }.map(&:first), "these have no licence text"
    assert_empty named.reject { |name, version, _, _| LOCKED.dig("node_modules/#{name}", "version") == version }.map(&:first), "these are not the locked version"
    assert_includes named.map(&:first), "three"
    assert_match(/Copyright.*three\.js authors/i, text)
  end

  test "the page of a collection has the name of the library, and fetches it from here only when it draws" do
    sign_in
    get "/c/#{fixture_collection.slug}"
    map = JSON.parse(response.body[%r{<script type="importmap"[^>]*>(.*?)</script>}m, 1])

    assert_match(%r{\A/assets/3d-force-graph-\h+\.js\z}, map.fetch("imports").fetch(NAME))
    assert_no_match(/modulepreload/, response.body)
    assert_operator response.body.index('type="importmap"'), :<, response.body.index('src="/js/main.js"'), "a map after the first module is not read"
    get map.fetch("imports").fetch(NAME)

    assert_response :success
    assert_match(/javascript/, response.media_type)
  end

  test "the packages of a bundle are those with something in it, each once" do
    assert_equal %w[@babel/runtime three], GraphLibrary.packages(META)
  end

  test "a package says its version and its licence, whose text is read from its folder" do
    Dir.mktmpdir do |root|
      FileUtils.mkdir_p(File.join(root, "@scope/part"))
      File.write(File.join(root, "@scope/part/package.json"), JSON.generate(version: "1.2.3", license: "MIT"))
      File.write(File.join(root, "@scope/part/LICENSE.md"), "Do as you like.\n")
      FileUtils.mkdir_p(File.join(root, "bare"))
      File.write(File.join(root, "bare/package.json"), JSON.generate(version: "0.1.0"))

      assert_equal({ name: "@scope/part", version: "1.2.3", licence: "MIT", text: "Do as you like." }, GraphLibrary.about("@scope/part", root:))
      assert_equal({ name: "bare", version: "0.1.0", licence: "", text: "" }, GraphLibrary.about("bare", root:))
    end
  end

  test "the file of licences and the first line of the bundle name every package" do
    all = [ { name: "3d-force-graph", version: "1.0.0", licence: "MIT", text: "One." }, { name: "three", version: "0.2.0", licence: "MIT", text: "Two." },
            { name: "d3", version: "3.0.0", licence: "ISC", text: "Three." } ]

    assert_equal "3d-force-graph 1.0.0 (MIT)\nthree 0.2.0 (MIT)\nd3 3.0.0 (ISC)", GraphLibrary.summary(all)
    assert_match(/\A\/\/ 3d-force-graph 1\.0\.0 with three 0\.2\.0 and 1 more packages, as one module\./, GraphLibrary.banner(all))
    assert_equal 3, GraphLibrary.licences(all).scan(/^Licence: /).size
    assert_match(/^d3 3\.0\.0\nLicence: ISC\n=+\n\nThree\.\n/, GraphLibrary.licences(all))
  end

  test "a command that fails stops the build" do
    assert_raises(RuntimeError) { GraphLibrary.run("ruby", "-e", "exit 1") }
    assert_nil GraphLibrary.run("ruby", "-e", "exit 0")
  end
end
