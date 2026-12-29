require "test_helper"

class WorkerMemoryTest < ActiveSupport::TestCase
  ENVIRONMENT = { "HTM_SERVICE__NAME" => "garden", "HTM_ENV" => "test", "HTM_DATABASE__URL" => "postgresql://me@elsewhere:5433/garden_test" }.freeze

  def memory(number = 2, **env) = WorkerMemory.new(number, env: ENVIRONMENT.merge(env.stringify_keys))

  # What HTM is told, without a database
  Told = Struct.new(:opts, :disconnected, :service, :database) do
    def disconnect = self.disconnected = true
    def name=(name)
      self.service = name
    end

    def url=(url)
      self.database = url
    end
  end

  test "a worker's memory is named after the service, the worker and the environment, on the same server" do
    assert_equal [ "garden_w2", "garden_w2_test", "postgresql://me@elsewhere:5433/garden_w2_test" ], memory.then { [ it.service, it.name, it.url ] }
    assert_equal "postgresql://me@elsewhere/garden_w0_test?sslmode=require", memory(0, HTM_DATABASE__URL: "postgresql://me@elsewhere/garden_test?sslmode=require").url
    assert_equal "garden_w11_test", memory(11).name
  end

  test "HTM accepts the name: it is the service and the environment" do
    one = memory
    assert_equal one.name, "#{one.settings.fetch("HTM_SERVICE__NAME")}_#{ENVIRONMENT.fetch("HTM_ENV")}"
    assert_equal one.url, one.settings.fetch("HTM_DATABASE__URL")
    assert_equal one.service, one.settings.fetch("HTMSEEK_SERVICE_NAME")
  end

  test "the process is turned to it: the connection that the models keep, HTM's settings and the environment" do
    env  = ENVIRONMENT.dup
    told = Told.new({ database: "garden_test", uri: ENVIRONMENT["HTM_DATABASE__URL"], host: "elsewhere" })
    one  = WorkerMemory.new(1, env:).use!(db: told, config: Struct.new(:service, :database).new(told, told))

    assert_equal [ true, "garden_w1", "postgresql://me@elsewhere:5433/garden_w1_test" ], [ told.disconnected, told.service, told.database ]
    assert_equal({ database: "garden_w1_test", uri: "postgresql://me@elsewhere:5433/garden_w1_test", host: "elsewhere" }, told.opts)
    assert_equal [ "garden_w1", "garden_w1", "postgresql://me@elsewhere:5433/garden_w1_test" ], env.values_at("HTMSEEK_SERVICE_NAME", "HTM_SERVICE__NAME", "HTM_DATABASE__URL")
    assert_equal "garden_w1_test", one.name, "asked again, it is the same"
  end

  test "a service name that is a worker's is refused, so that the run's lock covers the workers' databases" do
    assert_nil WorkerMemory.refusal(ENVIRONMENT)
    assert_nil WorkerMemory.refusal({ "HTM_SERVICE__NAME" => "garden_west" })
    assert_equal "The service name garden_w3 is that of a worker of garden: its database belongs to the test runs of that name. " \
                 "Choose another HTMSEEK_SERVICE_NAME. No test was run.", WorkerMemory.refusal({ "HTM_SERVICE__NAME" => "garden_w3" })
  end

  test "the workers' databases of a service are told from all others" do
    names = WorkerMemory.names("garden")
    assert_equal %w[garden_w0_test garden_w12_test], %w[garden_w0_test garden_test garden_w12_test garden2_w1_test garden_w1_development xgarden_w1_test garden_w1_test_old garden_wx_test].grep(names)
  end

  test "this process reads the memory it was turned to, and its models do" do
    name = HTM.db.get(Sequel.function(:current_database))
    assert_equal [ name ] * 3, [ HTM.config.actual_database_name, HTM.config.expected_database_name, Collection.db.get(Sequel.function(:current_database)) ]
    assert_equal name, ENV.fetch("HTM_DATABASE__URL")[%r{[^/]+\z}]
    assert_match(parallel_worker_id ? /_w#{parallel_worker_id}_test\z/ : /(?<!_w\d)(?<!_w\d\d)_test\z/, name) # the same number of assertions either way
  end

  test "those that are there are found, in the order of their numbers, and those that are missing are made" do
    server = PG.connect(ENV.fetch("HTM_DATABASE__URL"))
    there  = WorkerMemory.left(server, ENVIRONMENT.fetch("HTM_SERVICE__NAME"))
    assert_empty there
    mine   = WorkerMemory.left(server, HTM.config.service_name.sub(WorkerMemory::WORKER, ""))
    assert_equal mine.sort_by { it[/\d+(?=_test)/].to_i }, mine
    assert_empty WorkerMemory.create(mine.size, env: ENV.to_h.merge("HTM_SERVICE__NAME" => HTM.config.service_name)), "none is made twice"
  ensure
    server&.close
  end
end
