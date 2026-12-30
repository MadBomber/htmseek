# The JavaScript libraries of others: vendor/npm, built into vendor/javascript. docs/running/libraries.md
namespace :htmseek do
  namespace :javascript do
    load_script = -> { require Rails.root.join("vendor/npm/build").to_s }

    desc "Ask npm whether a library in vendor/npm/package-lock.json has a known advisory; fails when one has. Needs npm and the net"
    task :audit do
      load_script.call
      ThirdPartyJavascript.audit
    end

    desc "Build vendor/javascript from vendor/npm/package.json and its lock file (the same as ruby vendor/npm/build.rb). Needs node, npm and the net"
    task :build do
      load_script.call
      ThirdPartyJavascript.build
    end
  end
end
