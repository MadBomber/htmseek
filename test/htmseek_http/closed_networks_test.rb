# frozen_string_literal: true

require_relative "http_case"

# No request goes to a computer that nobody outside may ask
class HttpClosedNetworksTest < Minitest::Test
  include HttpCase

  PUBLIC = "93.184.216.34"

  # What stays closed whatever the setting says
  NEVER = {
    "this server"                 => %w[127.0.0.1 127.8.9.10 0.0.0.0 0.1.2.3 ::1 :: ::ffff:127.0.0.1 ::127.0.0.1],
    "the neighbours on the cable" => %w[169.254.1.1 fe80::1 fe80::1%en0 ::ffff:169.254.1.1],
    "where clouds keep keys"      => %w[169.254.169.254 169.254.170.2 100.100.100.200 168.63.129.16 192.0.0.192 fd00:ec2::254 fd20:ce::254],
    "providers' and test nets"    => %w[100.64.0.1 192.0.0.1 192.0.2.1 198.18.0.1 198.51.100.1 203.0.113.1 2001:db8::1 3fff::1],
    "many at once, and reserved"  => %w[224.0.0.1 239.1.2.3 240.0.0.1 255.255.255.255 ff02::1 fec0::1 4000::1 100::1 5f00::1],
    "tunnels to the old internet" => %w[64:ff9b::a00:1 64:ff9b:1::a00:1 2002:a00:1::1 2001:0:1::1 192.88.99.1],
    "what is no number"           => [ "", "example.org", "1.2.3", "10.0.0.1/8x" ]
  }.freeze

  # The own network, which allow_intranet opens
  NEARBY = %w[10.1.2.3 172.16.0.1 172.31.255.255 192.168.1.1 fd12:3456::1 fc00::1 ::ffff:10.0.0.1].freeze

  OPEN = [ PUBLIC, "172.32.0.1", "192.169.0.1", "11.0.0.1", "2606:2800:220:1::1", "2a00:1450::1" ].freeze

  def test_what_is_always_closed
    NEVER.each { |what, numbers| numbers.product([ true, false ]).each { |ip, intranet| refute Numbers.open?(ip, intranet:), "#{what}: #{ip}" } }
  end

  def test_the_own_network_is_open_only_where_the_setting_says_so
    NEARBY.each { |ip| assert_equal [ false, true ], [ false, true ].map { |intranet| Numbers.open?(ip, intranet:) }, ip }
  end

  def test_the_public_internet_is_open
    OPEN.product([ true, false ]).each { |ip, intranet| assert Numbers.open?(ip, intranet:), ip }
  end

  def test_the_setting_is_off_as_shipped_and_read_anew_for_every_connection
    refute Htmseek::Http.intranet?
    numbers = Network.new(1)
    with_names("wiki.example" => [ "10.0.0.5" ]) do
      with_intranet { assert_equal "10.0.0.5", numbers.number("wiki.example") }
      assert_raises(Closed) { numbers.number("wiki.example") }
    end
  end

  def test_a_name_that_leads_into_the_own_network_is_not_asked
    asked = serve("/a", "secret")
    with_names("example.org" => [ "10.0.0.1" ]) { assert_match(/not on the public internet/, assert_raises(Closed) { client.get(A, want) }.message) }

    assert_not_requested asked
  end

  def test_one_closed_number_among_open_ones_is_enough
    [ [ PUBLIC, "10.0.0.1" ], [ PUBLIC, "::1" ], [] ].each do |numbers|
      with_names("example.org" => numbers) { assert_raises(Closed, numbers.inspect) { client.get(A, want) } }
    end
  end

  # The system's own look-up needs no network for these
  def test_numbers_in_other_spellings
    %w[2130706433 0x7f000001 127.1 [::1] [::ffff:7f00:1] 0].each do |host|
      Htmseek::Http.stub(:names, -> { Address.method(:look_up) }) { assert_raises(Closed, host) { client.get("http://#{host}/", want) } }
    end
  end

  # A name that is public when it is looked at, and another computer when it is asked
  def test_the_connection_goes_to_the_number_that_was_looked_at
    given   = []
    answers = [ [ PUBLIC ], [ "127.0.0.1" ] ]
    network = Network.new(20)
    Htmseek::Http.stub(:names, -> { ->(_host) { answers.shift } }) do
      Net::HTTP.stub(:start, ->(*where, **how) { given << [ where, how ] }) { 2.times { network.connect(URI("https://example.org/")) } }
    end

    given.each do |where, how|
      assert_equal [ "example.org", 443, nil ], where.first(3) # the last one: no proxy
      assert_equal [ PUBLIC, true ], how.values_at(:ipaddr, :use_ssl)
    end
    assert_equal 1, answers.size, "the name was looked up again"
  end

  def test_a_redirect_into_a_closed_network_is_refused_at_the_connection
    serve("/a", status: 302, headers: { "Location" => "https://wiki.example/" })
    inside = stub_request(:get, "https://wiki.example/")
    [ "10.0.0.1", "169.254.169.254", "127.0.0.1" ].each do |ip|
      with_names("example.org" => [ PUBLIC ], "wiki.example" => [ ip ]) { assert_raises(Closed, ip) { client(elsewhere: true).get(A, want) } }
    end

    assert_not_requested inside
  end

  def test_the_intranet_setting_opens_neither_this_server_nor_the_keys_of_a_cloud
    with_intranet do
      %w[127.0.0.1 169.254.169.254].each { |ip| with_names("example.org" => [ ip ]) { assert_raises(Closed, ip) { client.get(A, want) } } }
      serve("/a", "wiki")
      with_names("example.org" => [ "10.0.0.1" ]) { assert_equal "wiki", client.get(A, want).body }
    end
  end

  def test_robots_txt_is_not_asked_there_either
    rules = serve("/robots.txt")
    with_names("example.org" => [ "10.0.0.1" ]) { assert_raises(Htmseek::Unavailable) { client.get(A, want(robots: true)) } }

    assert_not_requested rules
  end

  def test_only_the_web
    [ "file:///etc/passwd", "ftp://example.org/", "gopher://example.org/", "example.org", "//example.org/", "https:///a", "javascript:alert(1)", "", nil ].each do |address|
      assert_raises(Refused, address.inspect) { client.get(address, want) }
    end
  end

  def test_redirects_out_of_the_web_or_into_the_own_network
    [ "file:///etc/passwd", "http://169.254.169.254/latest/meta-data/", "gopher://example.org/", "//localhost/", "https://[broken" ].each do |to|
      serve("/a", status: 302, headers: { "Location" => to })

      assert_raises(Refused, to) { client.get(A, want) }
    end
  end
end

# The same with real sockets, as WebMock never opens one
class HttpRealServersTest < Minitest::Test
  include HttpCase

  def setup
    super
    WebMock.disable!
  end

  def teardown
    WebMock.enable!
    super
  end

  # @yieldparam port [Integer]
  # @yieldparam asked [Array<String>] the first line of each request
  def server(ip, answer)
    asked  = []
    socket = TCPServer.new(ip, 0)
    thread = Thread.new do
      loop do
        Thread.new(socket.accept) do |connection|
          asked << connection.gets
          nil until connection.gets.to_s.strip.empty?
          answer.call(connection)
        rescue SystemCallError, IOError
          nil # the client went away
        ensure
          connection.close
        end
      end
    end
    yield socket.addr[1], asked
  ensure
    thread&.kill
    socket&.close
  end

  def own_address = Socket.ip_address_list.find(&:ipv4_private?)&.ip_address || skip("this computer is in no network")

  def test_nothing_reaches_this_server_whatever_the_name
    server("127.0.0.1", ->(connection) { connection.write("HTTP/1.1 200 OK\r\n\r\nsecret") }) do |port, asked|
      with_names("rebound.example" => [ "127.0.0.1" ]) do
        [ true, false ].each { |open| with_intranet(open) { assert_raises(Closed) { client.get("http://rebound.example:#{port}/", want) } } }
      end

      assert_empty asked
    end
  end

  def test_the_intranet_is_read_when_it_is_open_and_redirects_from_there_are_checked
    ip   = own_address
    page = ->(connection) { connection.write("HTTP/1.1 200 OK\r\nContent-Type: text/html\r\nContent-Length: 5\r\n\r\nferns") }
    away = ->(connection) { connection.write("HTTP/1.1 302 Found\r\nLocation: http://rebound.example/\r\nContent-Length: 0\r\n\r\n") }
    with_names("wiki.example" => [ ip ], "rebound.example" => [ "127.0.0.1" ]) do
      server(ip, page) do |port, asked|
        assert_raises(Closed) { client.get("http://wiki.example:#{port}/", want) }
        assert_empty asked
        with_intranet { assert_equal "ferns", client.get("http://wiki.example:#{port}/", want).body }
      end
      server(ip, away) { |port, _| with_intranet { assert_raises(Closed) { client(elsewhere: true).get("http://wiki.example:#{port}/", want) } } }
    end
  end

  def test_a_server_that_sends_a_byte_now_and_then_has_one_time_for_all
    ip   = own_address
    drip = ->(connection) { connection.write("HTTP/1.1 200 OK\r\nContent-Type: text/html\r\n\r\n") && 100.times { connection.write("a") && sleep(0.05) } }
    with_names("wiki.example" => [ ip ]) do
      server(ip, drip) do |port, _|
        before = Pace.now
        with_intranet { assert_raises(Trouble) { client(longest: 0.3).get("http://wiki.example:#{port}/", want) } }

        assert_operator Pace.now - before, :<, 2
      end
    end
  end
end
