# frozen_string_literal: true

require_relative "http_case"

# No request goes to a computer that nobody outside may ask
class HttpClosedNetworksTest < Minitest::Test
  include HttpCase

  PUBLIC = "93.184.216.34"

  # What stays closed whatever the setting says
  NEVER = {
    "this server"                 => %w[127.0.0.1 127.8.9.10 0.0.0.0 0.1.2.3 ::1 :: ::ffff:127.0.0.1 ::127.0.0.1 100.100.100.100 fd7a:115c:a1e0::53],
    "the neighbours on the cable" => %w[169.254.1.1 fe80::1 fe80::1%en0 ::ffff:169.254.1.1],
    "where clouds keep keys"      => %w[169.254.169.254 169.254.170.2 100.100.100.200 168.63.129.16 192.0.0.192 fd00:ec2::254 fd20:ce::254],
    "test nets"                   => %w[192.0.0.1 192.0.2.1 198.18.0.1 198.51.100.1 203.0.113.1 2001:db8::1 3fff::1],
    "many at once, and reserved"  => %w[224.0.0.1 239.1.2.3 240.0.0.1 255.255.255.255 ff02::1 fec0::1 4000::1 100::1 5f00::1],
    "tunnels to the old internet" => %w[64:ff9b::a00:1 64:ff9b:1::a00:1 2002:a00:1::1 2001:0:1::1 192.88.99.1],
    "what is no number"           => [ "", "example.org", "1.2.3", "10.0.0.1/8x" ]
  }.freeze

  # The own networks, which allow_intranet opens. 100.64 to 100.127 are those of providers and of Tailscale
  NEARBY = %w[100.64.0.1 100.127.255.254 fd7a:115c:a1e0::1 10.1.2.3 172.16.0.1 172.31.255.255 192.168.1.1 fd12:3456::1 fc00::1 ::ffff:10.0.0.1].freeze

  OPEN = [ PUBLIC, "172.32.0.1", "192.169.0.1", "11.0.0.1", "100.63.255.255", "100.128.0.1", "2606:2800:220:1::1", "2a00:1450::1" ].freeze

  # @yield as if this computer had these numbers, beside 127.0.0.1
  def with_own(*ips, &) = Socket.stub(:ip_address_list, [ "127.0.0.1", *ips ].map { Addrinfo.ip(it) }, &)

  def setup
    super
    @own = Socket.ip_address_list
  end

  def test_this_server_is_closed_by_each_of_its_numbers
    own = %w[192.168.1.5 100.64.0.9 93.184.216.40 2a00:1450::9 fd12:3456::9]
    with_own(*own) do
      own.product([ true, false ]).each { |ip, intranet| refute Numbers.open?(ip, intranet:), ip }
      %w[::ffff:192.168.1.5 fd12:3456:0::9].each { |ip| refute Numbers.open?(ip, intranet: true), ip }
      assert Numbers.open?("192.168.1.6", intranet: true)
    end
    with_own { own.each { |ip| assert Numbers.open?(ip, intranet: true), ip } }
  end

  def test_its_real_numbers_are_closed_too
    @own.each { |address| [ true, false ].each { |intranet| refute Numbers.open?(address.ip_address, intranet:), address.ip_address } }
  end

  def test_its_numbers_are_looked_up_for_every_connection
    network = Network.new(1)
    with_names("wiki.example" => [ "10.0.0.5" ]) do
      with_intranet do
        with_own { assert_equal "10.0.0.5", network.number("wiki.example") }
        with_own("10.0.0.5") { assert_raises(Closed) { network.number("wiki.example") } }
      end
    end
  end

  def test_what_is_always_closed
    NEVER.each { |what, numbers| numbers.product([ true, false ]).each { |ip, intranet| refute Numbers.open?(ip, intranet:), "#{what}: #{ip}" } }
  end

  def test_the_own_network_is_open_only_where_the_setting_says_so
    with_own { NEARBY.each { |ip| assert_equal [ false, true ], [ false, true ].map { |intranet| Numbers.open?(ip, intranet:) }, ip } }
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

# The same with real sockets
class HttpRealServersTest < Minitest::Test
  include HttpCase::RealServers

  PAGE = ->(connection) { connection.write("HTTP/1.1 200 OK\r\nContent-Type: text/html\r\nContent-Length: 5\r\n\r\nferns") }

  def own_address = Socket.ip_address_list.find(&:ipv4_private?)&.ip_address

  def test_nothing_reaches_this_server_whatever_the_name_and_the_setting
    [ "127.0.0.1", *own_address ].each do |ip|
      server(ip, PAGE) do |port, asked|
        with_names("rebound.example" => [ ip ]) do
          [ true, false ].each { |open| with_intranet(open) { assert_raises(Closed, ip) { client.get("http://rebound.example:#{port}/", want) } } }
        end

        assert_empty asked
      end
    end
  end

  def test_a_server_that_may_be_asked_is_and_its_redirects_are_checked
    away = ->(connection) { connection.write("HTTP/1.1 302 Found\r\nLocation: http://rebound.example/\r\nContent-Length: 0\r\n\r\n") }
    with_names("wiki.example" => [ "127.0.0.1" ], "rebound.example" => [ "169.254.169.254" ]) do
      with_this_computer do
        server("127.0.0.1", PAGE) { |port, _| assert_equal "ferns", client.get("http://wiki.example:#{port}/", want).body }
        server("127.0.0.1", away) { |port, _| assert_raises(Closed) { client(elsewhere: true).get("http://wiki.example:#{port}/", want) } }
      end
    end
  end
end
