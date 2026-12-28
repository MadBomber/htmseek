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

  desc "Take the feeds and articles from before there were collections over into one. Can be done again. FROM=another/development.sqlite3"
  task adopt: :environment do
    from   = ENV["FROM"].presence || ActiveRecord::Base.connection_db_config.database
    before = Time.current
    abort "The memory's tables are older than this: run bin/rails htmseek:database first." unless HTM.db.table_exists?(:htmseek_documents)
    report = Htmseek::Pubmed::Adoption.new(Htmseek::Pubmed::OldTables.new(from)).call
    moved  = Htmseek::Crew::Pages.move_into(Htmseek::Pubmed::Adoption::COLLECTION[:slug])
    puts <<~DONE
      From #{from} into #{HTM.db.get(Sequel.function(:current_database))}, in #{(Time.current - before).round(1)} s.
      #{report}
      Pages of the crew that were moved: #{moved}.
    DONE
  rescue Htmseek::Pubmed::Adoption::Refused => e
    abort e.message
  end
end
