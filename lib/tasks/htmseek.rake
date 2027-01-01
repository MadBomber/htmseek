namespace :htmseek do
  namespace :database do
    # Before the environment, which opens the memory in development (HTM's railtie) and prints a trace for each
    # connection that finds no database. A server that cannot be reached is an error here, and ends it
    task :create do
      config = HTM::Database.default_config
      server = PG.connect(**config, dbname: "postgres")
      if server.exec_params("SELECT 1 FROM pg_database WHERE datname = $1", [ config[:dbname] ]).none?
        server.exec("CREATE DATABASE #{server.quote_ident(config[:dbname])}")
      end
    ensure
      server&.close
    end
  end

  desc "Create the memory's PostgreSQL database, empty, if it is not there, and bring its tables up to date"
  task database: %w[database:create environment] do
    ready = lambda do
      HTM::Database.setup
      puts Htmseek::Memory::Leftovers.told
    end
    # The tests' memory is not changed beside a test run. No other needs the lock, or anything of test/
    if Rails.env.test?
      require Rails.root.join("test/support/one_run").to_s
      OneRun.task(OneRun::Database.new(ENV.fetch("HTM_DATABASE__URL")), &ready)
    else
      ready.call
    end
    puts "#{HTM::Database.default_config[:dbname]} is ready."
  end

  desc "Give the documents the tags that their terms say now, at once: after a plugin with tags of its own was installed, removed or given another prefix. The daily sweep does the same"
  task tags: :environment do
    Collection.order(:id).all.each { |collection| puts "#{collection.name}: the tags of #{Htmseek::Memory::Refiling.new(collection).call} documents were written." }
  end
  desc "Create an account, or change its password: bin/rails htmseek:account EMAIL=you@example.org (asks for the password). ADMIN=no: may not change the settings"
  task account: :environment do
    require "io/console"
    email    = ENV["EMAIL"].presence || abort("Name the account: bin/rails htmseek:account EMAIL=you@example.org")
    password = ENV["PASSWORD"].presence || $stdin.getpass("Password (10 characters or more): ")
    role     = ENV["ADMIN"].presence&.downcase
    abort "ADMIN is yes or no, not #{ENV["ADMIN"].inspect}. Nothing was changed." unless [ nil, "yes", "no" ].include?(role)
    user     = User.find_or_initialize_by(email_address: email)
    user.password = password
    user.admin = role == "yes" if role
    abort user.errors.full_messages.to_sentence unless user.save
    user.sessions.destroy_all
    puts "#{user.email_address} can sign in, #{user.admin? ? "as an administrator" : "not an administrator"}."
  end
end
