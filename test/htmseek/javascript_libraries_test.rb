# frozen_string_literal: true

require "test_helper"
require "importmap/npm"
require Rails.root.join("vendor/npm/build").to_s

# The JavaScript of others is in this repository: each library in one named version, built by vendor/npm/build.rb into
# vendor/javascript with the licences of all that is in it. What is there is what was built, a page asks for a library by
# name when it needs it, and nobody else is asked for anything.
class JavascriptLibrariesTest < ActionDispatch::IntegrationTest
  Build   = ThirdPartyJavascript
  HERE    = Rails.root.join("vendor/npm")
  OUT     = Rails.root.join("vendor/javascript")
  WANTED  = JSON.parse(HERE.join("package.json").read)
  LOCKED  = JSON.parse(HERE.join("package-lock.json").read).fetch("packages").except("")
  BUILT   = JSON.parse(HERE.join("built.json").read)
  NAMES   = Build.groups.values.flatten.map { File.basename(it, ".js") }.freeze
  SCRIPTS = BUILT.fetch("files").keys.grep(/\.js\z/).freeze
  IMPORT  = /\bimport\s*(?:\{[^}]*\}\s*from\s*)?["']([\w@.\/:-]+)["']/ # as esbuild writes one: import{a as b}from"./c.js" and import"./c.js"
  # Which package a pin's version is that of, and what a page gets from the module
  PINS = { "3d-force-graph"   => %w[default BoxGeometry Mesh MeshLambertMaterial OctahedronGeometry SphereGeometry TorusGeometry],
           "float-tooltip"    => %w[default], "vega-embed" => %w[default], "vega-interpreter" => %w[expressionInterpreter] }.freeze

  # A piece of esbuild's metafile, as Build.contents reads it
  META = { "outputs" => {
    "/tmp/x/out.js" => { "inputs" => {
      "node_modules/three/build/three.core.js" => { "bytesInOutput" => 9 }, "node_modules/three/build/three.module.js" => { "bytesInOutput" => 5 },
      "node_modules/@babel/runtime/helpers/esm/extends.js" => { "bytesInOutput" => 3 }, "node_modules/unused/index.js" => { "bytesInOutput" => 0 },
      "node_modules/a/node_modules/b/index.js" => { "bytesInOutput" => 2 }, "entries/graph/out.js" => { "bytesInOutput" => 1 }
    } },
    "/tmp/x/chunk-ABCDEFGH.digested.js" => { "inputs" => {} }
  } }.freeze

  def code(file)   = OUT.join(file).read
  def banner(file) = OUT.join(file).open(&:gets)

  # @return [Array<String>] "name version" of each package that the first line of a built file names
  def inside(file) = banner(file)[%r{\A// #{Regexp.escape(file)}: (.*?)\. Made by vendor/npm/build\.rb}, 1].then { it == "only what it imports" ? [] : it.split(", ") }

  # @return [Array<String>] the files a built file imports, and the files those import
  def needs(file, seen = []) = code(file).scan(IMPORT).flatten.reject { seen.include?(it) }.reduce(seen) { |all, one| needs(File.basename(one), all << one) }

  test "every library is named in one exact version, and all it needs is locked with a hash" do
    all = WANTED.fetch("dependencies").merge(WANTED.fetch("devDependencies"))

    assert all.values.all? { it.match?(/\A\d+\.\d+\.\d+\z/) }, "no range: #{all}"
    assert_empty all.reject { |name, version| LOCKED.fetch("node_modules/#{name}").fetch("version") == version }
    assert_empty LOCKED.reject { |_, said| said["integrity"].to_s.start_with?("sha512-") && said["resolved"].to_s.start_with?("https://registry.npmjs.org/") }.keys
  end

  # What this does not show: that a build of today would give these bytes. Nothing builds in the tests (that needs npm and
  # the net), so a built file changed together with its line in built.json passes; a review rebuilds.
  test "what is in vendor/javascript is what built.json says was built, of the script, the package file, the lock file and the entries as they are" do
    there = OUT.children.map { it.basename.to_s } - [ ".keep" ]

    assert_equal BUILT.fetch("files").keys.sort, there.sort, "a file that the build did not make, or one it made is gone"
    assert_equal BUILT.fetch("files"), Build.sums(OUT.to_s, there), "a built file was changed by hand: ruby vendor/npm/build.rb"
    assert_equal BUILT.fetch("from"), Build.sums(HERE.to_s, Build.sources), "the build is older than what it is made from: ruby vendor/npm/build.rb"
    assert_equal BUILT, Build.built(there)
  end

  test "each module a page may import is pinned by its name, in the version that was built, and is not fetched before it is needed" do
    lines = Rails.root.join("config/importmap.rb").readlines(chomp: true)

    assert_equal PINS.keys.sort, NAMES.sort
    NAMES.each do |name|
      pin = Rails.application.importmap.packages.fetch(name)

      assert_equal [ "#{name}.js", false ], [ pin.path, pin.preload ]
      assert_includes lines, %(pin "#{name}", to: "#{name}.js", preload: false # @#{LOCKED.fetch("node_modules/#{name}").fetch("version")}), "the version, and nothing after it"
    end
  end

  test "what bin/importmap audit and outdated read of the pins is each library's locked version, exactly" do
    read = Importmap::Npm.new(Rails.root.join("config/importmap.rb")).packages_with_versions.to_h.slice(*NAMES)

    assert_equal NAMES.sort.to_h { [ it, LOCKED.fetch("node_modules/#{it}").fetch("version") ] }, read.sort.to_h
    assert_equal WANTED.fetch("dependencies").slice(*NAMES), read
  end

  test "each module gives the pages what they take from it" do
    PINS.each do |name, exports|
      given = code("#{name}.js").scan(/\bexport\s*\{([^}]*)\}/).flatten.join(",").split(",").map { it.split(/\s+as\s+/).last.strip }

      assert_equal exports.sort, given.sort, name
    end
  end

  test "the files are whole: they ask nobody else for a script, and what they import is beside them" do
    SCRIPTS.each do |file|
      assert_no_match(/\bfrom\s*["']https?:|\bimport\s*\(\s*["']https?:|\bimportScripts\s*\(/, code(file), file)
      assert_empty code(file).scan(IMPORT).flatten.reject { it.match?(%r{\A\./chunk-\w+\.digested\.js\z}) && SCRIPTS.include?(File.basename(it)) }, file
    end
    assert_empty SCRIPTS.grep(/chunk/) - NAMES.flat_map { needs("#{it}.js") }.map { File.basename(it) }, "a chunk that nothing imports"
  end

  test "nothing is there twice for one page: the tooltip is the graph's own, and three.js is in one file" do
    homes = ->(package) { SCRIPTS.select { |file| inside(file).any? { it.start_with?("#{package} ") } } }

    assert_equal 1, homes.call("float-tooltip").size
    assert_equal homes.call("float-tooltip"), needs("float-tooltip.js").map { File.basename(it) } & needs("3d-force-graph.js").map { File.basename(it) }
    assert_equal %w[3d-force-graph.js], homes.call("three")
    assert_equal %w[vega-embed.js], homes.call("vega")
    assert_equal 1, homes.call("vega-interpreter").size
    assert_empty needs("3d-force-graph.js") & needs("vega-embed.js"), "the Graph tab fetches nothing of the charts, and they nothing of it"
  end

  test "every package in a built file has its licence beside them, in the version that is in it" do
    text   = OUT.join(Build::LICENCES).read
    named  = text.scan(/^={78}\n(\S+) (\S+)\nLicence: ([^\n]*)\n={78}\n\n(.*?)(?=\n={78}\n|\z)/m)
    locked = LOCKED.map { |folder, said| "#{folder.split("node_modules/").last} #{said.fetch("version")}" } + Build::INLINED.map { "#{it[:name]} #{it[:version]}" }

    assert_equal SCRIPTS.flat_map { inside(it) }.uniq.sort, named.map { |name, version, _, _| "#{name} #{version}" }.sort
    assert_empty named.select { |_, _, licence, words| licence.empty? || words.strip.size < 200 }.map(&:first), "these have no licence text"
    assert_empty named.map { |name, version, _, _| "#{name} #{version}" } - locked, "these are not a locked version"
    WANTED.fetch("dependencies").each { |name, version| assert_includes named.map { it.first(2) }, [ name, version ] }
    assert_match(/Copyright.*three\.js authors/i, text)
    SCRIPTS.each { assert_includes text, "\n#{it}: #{inside(it).join(', ')}\n" }
  end

  test "a package that another has inside its own file has its licence too, and so has what a package took from elsewhere" do
    text  = OUT.join(Build::LICENCES).read
    signs = Build::INLINED.to_h { [ it[:sign], "#{it[:name]} #{it[:version]}" ] }

    assert_equal [ "JSON-Patch", "SEMVER_SPEC_VERSION", "Expected coords to contain numbers.", "134217729", "_intern" ], signs.keys
    signs.each do |sign, package|
      homes = SCRIPTS.select { code(it).include?(sign) }

      assert_equal sign == "_intern" ? %w[3d-force-graph.js vega-embed.js] : %w[vega-embed.js], homes, sign
      homes.each { assert_includes inside(it), package }
      assert_match(/^#{Regexp.escape(package)}\nLicence: (MIT|ISC|Unlicense)\n={78}\n\nInside the file of (vega-embed|d3-delaunay|d3-array), which brings it built in\.\n\n.{200}/m, text)
    end
    assert_match(/^3d-force-graph\.js: .*\binternmap 2\.0\.3\b/, text, "d3-array has it inside for the Graph tab too, where nothing else brings it")
    assert_match(/Permission to use, copy, modify, and\/or distribute this software/, text[/^semver \S+\nLicence: ISC\n={78}\n.*?(?=\n={78}\n)/m])
    assert_match(/Copyright \(c\) \d+, Mapbox/, text[/^delaunator \S+\nLicence: ISC\n={78}\n.*?(?=\n={78}\n)/m])
    assert_match(/This is free and unencumbered software released into the public domain/, text[/^robust-predicates \S+\nLicence: Unlicense\n={78}\n.*?(?=\n={78}\n)/m])
    [ "Copyright (c) 2013, Jason Davies.", "Copyright 2020 Google LLC.", "Copyright (c) 2017 Evgeny Poberezkin", "ISC license, Copyright 2018 Vladimir Agafonkin.", "Copyright (C) 2013 Ariya Hidayat" ].each { assert_includes text, it }
  end

  test "the page of a collection has the names of the libraries, and fetches them from here only when it needs them" do
    sign_in
    get "/c/#{fixture_collection.slug}"
    map = JSON.parse(response.body[%r{<script type="importmap"[^>]*>(.*?)</script>}m, 1]).fetch("imports")

    assert_no_match(/modulepreload/, response.body)
    assert_operator response.body.index('type="importmap"'), :<, response.body.index('src="/js/main.js"'), "a map after the first module is not read"
    NAMES.each do |name|
      assert_match(%r{\A/assets/#{Regexp.escape(name)}-\h+\.js\z}, map.fetch(name))
      [ map.fetch(name), *needs("#{name}.js").map { "/assets/#{File.basename(it)}" } ].each do |path|
        get path

        assert_response :success, path
        assert_match(/javascript/, response.media_type)
      end
    end
  end

  test "the charts take Vega from the import map and read its expressions without eval; the old address is gone" do
    charts = Rails.root.join("public/js/charts.js").read

    assert_match(/import\('vega-embed'\), import\('vega-interpreter'\)/, charts)
    assert_match(/ast: true, expr: interpreter/, charts)
    assert_no_match(%r{/vendor/|createElement\('script'\)}, charts)
    assert_no_match(/unsafe-eval|unsafe_eval/, Rails.root.join("config/initializers/content_security_policy.rb").read)
    get "/vendor/vega.js"

    assert_response :not_found
  end

  test "the packages of a built file are those with something in it, each folder once" do
    assert_equal({ "chunk-ABCDEFGH.digested.js" => [], "out.js" => %w[node_modules/@babel/runtime node_modules/a/node_modules/b node_modules/three] }, Build.contents(META))
    assert_equal({ "a.js" => %w[x y], "b.js" => %w[z], "c.js" => [] }, Build.merged([ { "b.js" => %w[z], "a.js" => %w[y] }, { "c.js" => [], "a.js" => %w[x y] } ]))
    assert_equal({}, Build.merged([]))
  end

  test "the files of a package that are built in are those with bytes in a built file, and their notices are read without the signs of a comment" do
    assert_equal({ "node_modules/@babel/runtime" => %w[node_modules/@babel/runtime/helpers/esm/extends.js], "node_modules/a/node_modules/b" => %w[node_modules/a/node_modules/b/index.js],
                   "node_modules/three" => %w[node_modules/three/build/three.core.js node_modules/three/build/three.module.js] }, Build.inputs([ META, META ]))
    code = "/*!\n * Part X\n * (c) 2017 A. Writer\n */\nvar a = 1; // counts\n/* nothing to say */\n  // Copyright (c) 2018 B. Other\n  // All rights reserved.\nvar b = '/* Copyright */';\n/** @license MIT */\n/*!\n * Part X\n * (c) 2017 A. Writer\n */\n"

    assert_equal [ "Part X\n(c) 2017 A. Writer", "Copyright (c) 2018 B. Other\nAll rights reserved.", "Copyright", "@license MIT" ], Build.notices(code)
    assert_empty Build.notices("var a = 1; // nothing\n")
  end

  test "a package inside another is found by its sign in a built file that has the other" do
    Dir.mktmpdir do |here|
      File.write(File.join(here, "LICENSE"), "Do as you like.\n")
      File.write(File.join(here, "package.json"), JSON.generate(name: "inner", dependencies: { "innermost" => "1" }))
      list = [ { within: "outer", sign: "INNER_SIGN", name: "inner", version: "1.0.0", licence: "MIT", from: "LICENSE" } ]
      outer = [ { name: "outer", version: "2.0.0" } ]

      assert_equal [ { name: "inner", version: "1.0.0", licence: "MIT", within: "outer", text: "Do as you like.", notices: [], needs: %w[innermost] } ],
                   Build.inlined("x.INNER_SIGN=1", outer, list:, here:)
      assert_empty Build.inlined("nothing of it", outer, list:, here:)
      assert_empty Build.inlined("x.INNER_SIGN=1", [ { name: "another", version: "1" } ], list:, here:), "the sign alone is a word"
    end
    part = Build.part({ name: "inner", version: "1.0.0", licence: "MIT", within: "outer", text: "Do as you like.", notices: [] })

    assert_equal "#{'=' * 78}\ninner 1.0.0\nLicence: MIT\n#{'=' * 78}\n\nInside the file of outer, which brings it built in.\n\nDo as you like.\n", part
    assert_match(/\n\nTwo\.\n\nIn the files of three that were built in:\n\nA\.\n\nB\.\n\z/, Build.part({ name: "three", version: "0.2.0", licence: "MIT", text: "Two.", notices: %w[A. B.] }))
  end

  test "a package says its version and its licence, whose text is read from its folder" do
    Dir.mktmpdir do |here|
      FileUtils.mkdir_p(File.join(here, "node_modules/@scope/part"))
      File.write(File.join(here, "node_modules/@scope/part/package.json"), JSON.generate(name: "@scope/part", version: "1.2.3", license: "MIT", dependencies: { "bare" => "^0.1.0" }))
      File.write(File.join(here, "node_modules/@scope/part/LICENSE.md"), "Do as you like.\n")
      File.write(File.join(here, "node_modules/@scope/part/index.js"), "/* (c) 2020 Somebody */\n")
      FileUtils.mkdir_p(File.join(here, "node_modules/a/node_modules/bare"))
      File.write(File.join(here, "node_modules/a/node_modules/bare/package.json"), JSON.generate(name: "bare", version: "0.1.0"))

      assert_equal({ folder: "node_modules/@scope/part", name: "@scope/part", version: "1.2.3", licence: "MIT", text: "Do as you like.", notices: [ "(c) 2020 Somebody" ], needs: %w[bare] },
                   Build.about("node_modules/@scope/part", %w[node_modules/@scope/part/index.js], here:))
      assert_equal({ folder: "node_modules/a/node_modules/bare", name: "bare", version: "0.1.0", licence: "", text: "", notices: [], needs: [] }, Build.about("node_modules/a/node_modules/bare", here:))
    end
  end

  test "a dependency that is in no built file is explained, or the build stops" do
    all = [ { name: "outer", version: "2.0.0", needs: %w[inner types shell missing] }, { name: "inner", version: "1.0.0", needs: %w[innermost] }, { name: "plain", version: "3.0.0" } ]

    assert_equal [ "inner 1.0.0 needs innermost", "outer 2.0.0 needs missing" ], Build.unexplained(all, absent: { "types" => "types only", "shell" => "its command line" })
    assert_empty Build.unexplained(all.first(2) + [ { name: "innermost", version: "1" }, { name: "missing", version: "1" } ], absent: { "types" => "", "shell" => "" })
    assert_equal [ "outer 2.0.0 needs missing" ], Build.unexplained(all, read: %w[innermost], absent: { "types" => "", "shell" => "" }), "read and nothing of it kept"
    assert_empty Build::ABSENT.keys & SCRIPTS.flat_map { inside(it) }.map { it.split.first }, "what is said to be in no built file is in one"
    assert Build::ABSENT.values.all? { it.size > 8 }, "each with its reason"
  end

  test "the packages esbuild read for a group are known by name, kept or not" do
    meta = { "inputs" => { "entries/graph/a.js" => {}, "node_modules/three/build/three.module.js" => {}, "node_modules/three/src/x.js" => {},
                           "node_modules/a/node_modules/@scope/part/index.js" => {}, "node_modules/d3-format/src/index.js" => {} } }

    assert_equal %w[@scope/part d3-format three], Build.read(meta)
  end

  test "the file of licences and the first line of a built file name every package, each once" do
    three = { name: "three", version: "0.2.0", licence: "MIT", text: "Two." }
    d3    = { name: "d3", version: "3.0.0", licence: "ISC", text: "Three." }
    files = { "a.js" => [ three, d3, d3.merge(folder: "elsewhere") ], "chunk-X.digested.js" => [], "b.js" => [ d3, d3.merge(version: "3.0.1") ] }
    text  = Build.licences(files)

    assert_equal "d3 3.0.0, three 0.2.0", Build.named(files["a.js"])
    assert_equal %w[3.0.0 3.0.1 0.2.0], Build.sorted(files.values.flatten).map { it[:version] }
    assert_match(%r{\A// a\.js: d3 3\.0\.0, three 0\.2\.0\. Made by vendor/npm/build\.rb from vendor/npm/package-lock\.json; not to be changed by hand\. The licences are in LICENSES\.txt\z}, Build.banner("a.js", files["a.js"]))
    assert_match(%r{\A// b\.js: only what it imports\. Made by}, Build.banner("b.js", []))
    assert_equal 3, text.scan(/^Licence: /).size
    assert_includes text, "\na.js: d3 3.0.0, three 0.2.0\nchunk-X.digested.js: \nb.js: d3 3.0.0, d3 3.0.1\n\nd3 3.0.0 (ISC)\nd3 3.0.1 (ISC)\nthree 0.2.0 (MIT)\n"
    assert_match(/^d3 3\.0\.1\nLicence: ISC\n=+\n\nThree\.\n/, text)
  end

  test "what was built is written down with what it was built from, and the next build takes away what the last one made" do
    Dir.mktmpdir do |here|
      out, record = File.join(here, "out"), File.join(here, "built.json")
      FileUtils.mkdir_p([ out, File.join(here, "entries/graph"), File.join(here, "entries/charts") ])
      { "build.rb" => "", "package.json" => "{}", "package-lock.json" => "{}", "entries/graph/b.js" => "b", "entries/graph/a.js" => "a", "entries/charts/c.js" => "c", "entries/stray.js" => "" }.each { |name, text| File.write(File.join(here, name), text) }
      { "a.js" => "one", "chunk-OLD.digested.js" => "old", "theirs.js" => "kept" }.each { |name, text| File.write(File.join(out, name), text) }

      assert_equal({ "charts" => %w[entries/charts/c.js], "graph" => %w[entries/graph/a.js entries/graph/b.js] }, Build.groups(here))
      assert_equal %w[build.rb package.json package-lock.json entries/charts/c.js entries/graph/a.js entries/graph/b.js], Build.sources(here)
      assert_equal({ "a.js" => Digest::SHA256.hexdigest("one"), "chunk-OLD.digested.js" => Digest::SHA256.hexdigest("old") }, Build.sums(out, %w[chunk-OLD.digested.js a.js]))
      said = Build.built(%w[a.js chunk-OLD.digested.js], here:, out:)

      assert_equal [ Build.sources(here).sort, %w[a.js chunk-OLD.digested.js] ], [ said["from"].keys, said["files"].keys ]
      assert_equal Digest::SHA256.hexdigest("{}"), said.dig("from", "package-lock.json")
      assert_empty Build.clear(out:, record:), "nothing was built before"
      File.write(record, JSON.generate(said.merge("files" => said["files"].merge("../package.json" => "x"))))
      Build.clear(out:, record:)

      assert_equal %w[theirs.js], Dir.children(out)
      assert_path_exists File.join(here, "package.json"), "only what is in the folder of the built files"
    end
  end

  test "a built file gets its first line, the licences are written beside it, and each says how large it is" do
    Dir.mktmpdir do |here|
      from, out = File.join(here, "from"), File.join(here, "out")
      FileUtils.mkdir_p(from)
      File.write(File.join(from, "a.js"), "export{};\n")
      names = Build.write(from, { "a.js" => [ { name: "d3", version: "3.0.0", licence: "ISC", text: "Three." } ] }, out:)

      assert_equal %w[a.js LICENSES.txt], names
      assert_equal "#{Build.banner('a.js', [ { name: 'd3', version: '3.0.0' } ])}\nexport{};\n", File.read(File.join(out, "a.js"))
      assert_match(/^d3 3\.0\.0\nLicence: ISC/, File.read(File.join(out, "LICENSES.txt")))
      assert_match(/\A +#{File.size(File.join(out, 'LICENSES.txt'))} +\d+  LICENSES\.txt\n +#{File.size(File.join(out, 'a.js'))} +\d+  a\.js\z/, Build.sizes(out, names))
    end
  end

  test "a command that fails stops the build, and the audit is npm's, of the lock file" do
    assert_raises(RuntimeError) { Build.run("ruby", "-e", "exit 1") }
    assert_nil Build.run("ruby", "-e", "exit 0")
    asked = []
    Build.stub(:run, ->(*command) { asked << command }) { Build.audit }

    assert_equal [ %w[npm audit --package-lock-only] ], asked
  end

  test "the task that asks for advisories is there, and is the build script's" do
    Rails.application.load_tasks unless defined?(Rake::Task) && Rake::Task.task_defined?("htmseek:javascript:audit")
    asked = 0
    Build.stub(:audit, -> { asked += 1 }) { Rake::Task["htmseek:javascript:audit"].execute }

    assert_equal 1, asked
    assert Rake::Task.task_defined?("htmseek:javascript:build")
  end
end
