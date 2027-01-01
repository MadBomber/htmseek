require "test_helper"
require "rake"
require "minitest/mock"

# bin/rails htmseek:database, and the making of the database that comes before the application starts
class DatabaseTaskTest < ActiveSupport::TestCase
  NAME = "#{HTM::Database.default_config[:dbname]}_made_#{Process.pid}"

  setup    { Rails.application.load_tasks unless Rake::Task.task_defined?("htmseek:database") }
  teardown { server { it.exec("DROP DATABASE #{it.quote_ident(NAME)}") } if made? }

  def server
    connection = PG.connect(**HTM::Database.default_config, dbname: "postgres")
    yield connection
  ensure
    connection&.close
  end

  def made? = server { it.exec_params("SELECT 1 FROM pg_database WHERE datname = $1", [ NAME ]).any? }

  def create(**config)
    HTM::Database.stub(:default_config, { **HTM::Database.default_config, dbname: NAME, **config }) do
      Rake::Task["htmseek:database:create"].tap(&:reenable).invoke
    end
  end

  test "the database is made before the application starts, which opens it" do
    assert_equal %w[database:create environment], Rake::Task["htmseek:database"].prerequisites
    assert_empty Rake::Task["htmseek:database:create"].prerequisites
  end

  test "it is made when it is not there, and left alone when it is" do
    assert_not made?
    2.times { create }
    assert_predicate self, :made?
  end

  test "a server that cannot be reached is an error" do
    assert_raises(PG::ConnectionBad) { create(host: "127.0.0.1", port: 1) }
  end
end
