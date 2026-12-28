namespace :htmseek do
  desc "Create the memory's PostgreSQL database, empty, if it is not there, and bring its tables up to date"
  task database: :environment do
    config = HTM::Database.default_config
    server = PG.connect(**config, dbname: "postgres")
    if server.exec_params("SELECT 1 FROM pg_database WHERE datname = $1", [ config[:dbname] ]).none?
      server.exec("CREATE DATABASE #{server.quote_ident(config[:dbname])}")
    end
    HTM::Database.setup
    puts "#{config[:dbname]} is ready."
  ensure
    server&.close
  end

  desc "Create an account, or change its password: bin/rails htmseek:account EMAIL=you@example.org (asks for the password)"
  task account: :environment do
    require "io/console"
    email    = ENV["EMAIL"].presence || abort("Name the account: bin/rails htmseek:account EMAIL=you@example.org")
    password = ENV["PASSWORD"].presence || $stdin.getpass("Password (10 characters or more): ")
    user     = User.find_or_initialize_by(email_address: email)
    user.password = password
    abort user.errors.full_messages.to_sentence unless user.save
    user.sessions.destroy_all
    puts "#{user.email_address} can sign in."
  end
end
