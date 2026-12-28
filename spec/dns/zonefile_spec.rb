require "spec_helper"
require "dns/zonefile"

RSpec.describe "DNS::Zonefile" do
  it "should be versioned" do
    expect { DNS::Zonefile.const_get(:VERSION) }.to_not raise_error
  end

  it "should provide a way of parsing a string" do
    expect(DNS::Zonefile).to respond_to(:parse)
  end

  describe "parsing a zonefile string" do
    before(:each) do
      @zonefile = <<~ZONE
        ; Hi! I'm an example zonefile.
        $ORIGIN example.com.
        $TTL 86400; expire in 1 day.
        $OTHER abc
        ; line above has spaces at the end, but no comment
        @             IN  SOA  ns.example.com. hostmaster\\.awesome.example.com. (
        ;
                      2007120710 ; serial number of this zone file
                      ;two
                      ;comments
                      1d         ; slave refresh (1 day)
                      1d         ; slave retry time in case of a problem (1 day)
                      4W         ; slave expiration time (4 weeks)
                      3600       ; minimum caching time in case of failed lookups (1 hour)
                      )
        ; That's the SOA part done.
        
        ; Next comment line has nothing after the semi-colon.
        ;
        
        ; Let's start the resource records.
        example.com.  NS    ns                    ; ns.example.com is the nameserver for example.com
        example.com.  NS    ns.somewhere.com.     ; ns.somewhere.com is a backup nameserver for example.com
        example.com. IN     NS ns.example.net.    ; NS with class
        example.com. 60     NS ns.example.net.    ; NS with TTL
        example.com. 60 IN  NS ns.example.net.    ; NS with class and TTL
        example.com. IN 60  NS ns.example.net.    ; NS with TTL and class

        example.com.  A     10.0.0.1              ; ip address for "example.com". next line has spaces after the IP, but no actual comment.
        @             A     10.0.0.11
                      A     10.0.0.12             ; tertiary ip for "example.com"
        ns            A     10.0.0.2              ; ip address for "ns.example.com"
                  60  A     10.0.0.21             ; secondary ip for "ns.example.com" with TTL
        *             A     10.0.0.100            ; wildcard
        *.sub         A     10.0.0.101            ; subdomain wildcard
        with-class   IN  A   10.0.0.3             ; record that includes the class type of IN
        with-ttl  60     A   10.0.0.5             ; with a specified TTL
        ttl-class 60 IN  A   10.0.0.6             ; with TTL and class type
        class-ttl IN 60 A 10.0.0.7                ; with class type and TTL

        www           CNAME ns                    ; "www.example.com" is an alias for "ns.example.com"
        wwwtest       CNAME www                   ; "wwwtest.example.com" is another alias for "www.example.com"
        www2          CNAME ns.example.com.       ; yet another alias, with FQDN target
        
        ; Email... that'll be fun then
        example.com.  MX    10 mail.example.com.  ; mail.example.com is the mailserver for example.com
        @             MX    20 mail2.example.com. ; Similar to above line, but using "@" to say "use $ORIGIN"
        @             MX    50 mail3              ; Similar to above line, but using a host within this domain
        with-class  IN    MX  10 mail.example.com.; MX with class
        with-ttl    60    MX  10 mail.example.com.; MX with TTL
        ttl-class   60 IN MX  10 mail.example.com ; MX with TTL and class type
        class-ttl   IN 60 MX  10 mail.example.com ; MX with class type and TTL
        
        @             AAAA  2001:db8:a::1         ; IPv6, lowercase
        ns            AAAA  2001:DB8:B::1         ; IPv6, uppercase
        mail          AAAA  2001:db8:c::10.0.0.4  ; IPv6, with trailing IPv4-type address
        with-class  IN    AAAA 2001:db8:d::1      ; IPv6, with class
        with-ttl    60    AAAA 2001:db8:d::2      ; IPv6, with TTL
        ttl-class   60 IN AAAA 2001:db8:d::3      ; IPv6, with TTL and class type
        class-ttl   IN 60 AAAA 2001:db8:d::4      ; IPv6, with class type and TTL
        
        sip           NAPTR 100 10 "U" "E2U+sip" "!^.*$!sip:cs@example.com!i" .   ; NAPTR record
        sip2          NAPTR 100 10 "" "" "/urn:cid:.+@([^\\.]+\\.)(.*)$/\\2/i" .     ; another one
        with-class IN   NAPTR 100 10 "U" "E2U+sip" "!^.*$!sip:cs@example.com!i" .   ; with class
        with-ttl 60     NAPTR 100 10 "U" "E2U+sip" "!^.*$!sip:cs@example.com!i" .   ; with ttl
        ttl-class 60 IN NAPTR 100 10 "U" "E2U+sip" "!^.*$!sip:cs@example.com!i" .   ; with ttl and class
        class-ttl IN 60 NAPTR 100 10 "U" "E2U+sip" "!^.*$!sip:cs@example.com!i" .   ; with class and ttl
        
        _xmpp-server._tcp   SRV   5 0 5269 xmpp-server.l.google.com.  ; SRV record
        
        sshfp SSHFP 4 2 9e:1a:5e:27:16:4d:2a:13:90:2c:64:41:bd:25:fd:35 ; SSHFP record
        with-ttl 60 SSHFP 4 2 9e:1a:5e:27:16:4d:2a:13:90:2c:64:41:bd:25:fd:35 ; SSHFP record with class
        with-class IN SSHFP 4 2 9e:1a:5e:27:16:4d:2a:13:90:2c:64:41:bd:25:fd:35 ; SSHFP record with ttl
        ttl-class 60 IN SSHFP 4 2 9e:1a:5e:27:16:4d:2a:13:90:2c:64:41:bd:25:fd:35 ; SSHFP record with ttl and class
        class-ttl IN 60 SSHFP 4 2 9e:1a:5e:27:16:4d:2a:13:90:2c:64:41:bd:25:fd:35 ; SSHFP record with class and ttl
        
        _443._tcp TLSA 3 1 1 2bb183af273adee2e6c7c6c4c3b9a5d8a5a5c5c5c5c5c5c5c5c5c5c5c5c5c5c5 ; TLSA record
        with-ttl 60 TLSA 3 1 1 2bb183af273adee2e6c7c6c4c3b9a5d8a5a5c5c5c5c5c5c5c5c5c5c5c5c5c5c5 ; TLSA record with ttl
        with-class IN TLSA 3 1 1 2bb183af273adee2e6c7c6c4c3b9a5d8a5a5c5c5c5c5c5c5c5c5c5c5c5c5c5c5 ; TLSA record with class
        ttl-class 60 IN TLSA 3 1 1 2bb183af273adee2e6c7c6c4c3b9a5d8a5a5c5c5c5c5c5c5c5c5c5c5c5c5c5c5 ; TLSA record with ttl and class
        class-ttl IN 60 TLSA 3 1 1 2bb183af273adee2e6c7c6c4c3b9a5d8a5a5c5c5c5c5c5c5c5c5c5c5c5c5c5c5 ; TLSA record with class and ttl
        tlsa-spaces TLSA 3 1 1 2bb1 83af 273a dee2 e6c7 c6c4 c3b9 a5d8 ; TLSA record with spaces in certificate data
        
        _443._wss     SVCB 1 . alpn=h2,h3
        svcb-ttl 60   SVCB 1 . alpn=h2,h3
        svcb-class IN SVCB 1 . alpn=h2,h3
        svcb-alias    SVCB 0 target.example.com.
        svcb-flag     SVCB 1 . alpn=h2 no-default-alpn
        svcb-quoted   SVCB 1 . alpn=h2 ech="dGVzdA==" ; comment after svcparams
        example.com.  3600 IN HTTPS 1 . alpn=h2,h3 ipv4hint=192.0.2.1
        https-ttl 60  HTTPS 1 . alpn=h2,h3
        https-alias   HTTPS 0 cdn.example.com.
        
        ; TXT record, with embedded semicolons
        _domainkey    TXT   "v=DKIM1\\;g=*\\;k=rsa\\; p=4tkw1bbkfa0ahfjgnbewr2ttkvahvfmfizowl9s4g0h28io76ndow25snl9iumpcv0jwxr2k"
        with_ms_txt   TXT   ( "Some text" )
        
        @             TXT   "some other \\"message\\" goes here" ; embedded quotes
        long          TXT   "a multi-segment TXT record" "usually used for really long TXT records" "since each segment can only span 255 chars"
        unquoted      TXT   some text data
        with-eq       TXT   MS=example
        
        multiline     TXT   "A TXT record
        split across multiple lines
        with LF and CRLF line endings"
        
        with-underscore TXT abc_123
        with-dot  TXT a.b
        with-dash TXT a-b
        with-at TXT a@b
        with-colon TXT a:b
        with-tilde TXT a~b

        with-ttl 60 TXT "example"
        with-class IN TXT "example"
        ttl-class 60 IN TXT "example"
        class-ttl IN 60 TXT "example"
        
        @             CAA   0 issue "letsencrypt.org"
        issuewild     CAA   0 issuewild "comodoca.com"
        iodef         CAA   0 iodef "mailto:example@example.com"
        with-class IN   CAA 0 issue "letsencrypt.org"
        with-ttl  60    CAA 0 issue "letsencrypt.org"
        ttl-class 60 IN CAA 0 issue "letsencrypt.org"
        class-ttl IN 60 CAA 0 issue "letsencrypt.org"
        
        ; Microsoft AD DNS Examples with Aging.
        with-age [AGE:999992222] 60     A   10.0.0.7             ; with a specified AGE
        with-age-aaaa [AGE:999992222] 60     AAAA   10.0.0.8             ; with a specified AGE
        _ldap._tcp.pupy._sites.dc._msdcs [AGE:3636525]	600	SRV	0 100 389	host01.ad
        P229392922               [AGE:3636449]	172800	CNAME	printer01.ad
        
        @ SPF   "v=spf1 a a:other.domain.com ~all" ; SPF (deprecated)
        with-class    IN  SPF   "v=spf1 a a:other.domain.com ~all" ; SPF with class
        with-ttl  60      SPF   "v=spf1 a a:other.domain.com ~all" ; SPF with ttl
        ttl-class 60  IN  SPF   "v=spf1 a a:other.domain.com ~all" ; SPF with ttl and class
        class-ttl IN  60  SPF   "v=spf1 a a:other.domain.com ~all" ; SPF with class and ttl
        
        44 PTR @
        45 IN    PTR   @
        46 60    PTR @
        47 60 IN PTR @
        48 IN 60 PTR @
        
        eam 900 IN SRV 5 0 5269 www
        eam IN 900 SRV 5 0 5269 www
        eam IN SRV 5 0 5269 www
        eam 900 SRV 5 0 5269 www
        eam SRV 5 0 5269 www
        
        eam 900 IN CNAME www
        eam IN 900 CNAME www
        eam IN CNAME www
        eam 900 CNAME www
        eam CNAME www
        
        $ORIGIN test.example.com.
        $TTL 3600; expire in 1 day.
        @             A     10.1.0.1              ; Test with alternate origin
                      MX    10  mail.example.com.
        www           A     10.1.0.2              ; www.test.example.com.
        
      ZONE
    end

    it "should set the origin correctly" do
      zone = DNS::Zonefile.parse(@zonefile)
      expect(zone.origin).to eq("@")
    end

    it "should interpret the origin correctly" do
      zone = DNS::Zonefile.load(@zonefile)
      expect(zone.soa.origin).to eq("example.com.")
    end

    it "should set the zone variables correctly" do
      zone = DNS::Zonefile.parse(@zonefile)
      expect(zone.variables["TTL"]).to eq("86400")
      expect(zone.variables["ORIGIN"]).to eq("example.com.")
    end

    it "should interpret the SOA correctly" do
      zone = DNS::Zonefile.load(@zonefile)
      soa = zone.soa
      expect(soa.klass).to eq("IN")
      expect(soa.ttl).to eq(86400)
      expect(soa.nameserver).to eq("ns.example.com.")
      expect(soa.responsible_party).to eq('hostmaster\.awesome.example.com.')
      expect(soa.serial).to eq(2007120710)
      expect(soa.refresh_time).to eq(86400)
      expect(soa.retry_time).to eq(86400)
      expect(soa.expiry_time).to eq(2419200)
      expect(soa.nxttl).to eq(3600)
    end

    it "should build the correct number of resource records" do
      zone = DNS::Zonefile.parse(@zonefile)
      expect(zone.rr.size).to eq(112)
    end

    it "should build the correct NS records" do
      zone = DNS::Zonefile.load(@zonefile)
      ns_records = zone.records_of DNS::Zonefile::NS
      expect(ns_records.size).to eq(6)

      expect(ns_records.detect { |ns|
        ns.host == "example.com." && ns.nameserver == "ns.example.com."
      }).to_not be_nil

      expect(ns_records.detect { |ns|
        ns.host == "example.com." && ns.nameserver == "ns.somewhere.com." && ns.ttl == 86400
      }).to_not be_nil
    end

    it "should build the correct A records" do
      zone = DNS::Zonefile.load(@zonefile)
      a_records = zone.records_of DNS::Zonefile::A
      expect(a_records.size).to eq(14)

      expect(a_records.detect { |a|
        a.host == "example.com." && a.address == "10.0.0.1"
      }).to_not be_nil

      expect(a_records.detect { |a|
        a.host == "example.com." && a.address == "10.0.0.11"
      }).to_not be_nil

      expect(a_records.detect { |a|
        a.host == "example.com." && a.address == "10.0.0.12"
      }).to_not be_nil

      expect(a_records.detect { |a|
        a.host == "ns.example.com." && a.address == "10.0.0.2" && a.ttl == 86400
      }).to_not be_nil

      expect(a_records.detect { |a|
        a.host == "ns.example.com." && a.address == "10.0.0.21" && a.ttl == 60
      }).to_not be_nil

      expect(a_records.detect { |a|
        a.host == "*.example.com." && a.address == "10.0.0.100"
      }).to_not be_nil

      expect(a_records.detect { |a|
        a.host == "*.sub.example.com." && a.address == "10.0.0.101"
      }).to_not be_nil

      expect(a_records.detect { |a|
        a.host == "with-class.example.com." && a.address == "10.0.0.3" && a.ttl == 86400
      }).to_not be_nil

      expect(a_records.detect { |a|
        a.host == "with-ttl.example.com." && a.address == "10.0.0.5" && a.ttl == 60
      }).to_not be_nil

      expect(a_records.detect { |a|
        a.host == "with-age.example.com." && a.address == "10.0.0.7" && a.ttl == 60
      }).to_not be_nil

      expect(a_records.detect { |a|
        a.host == "ttl-class.example.com." && a.address == "10.0.0.6" && a.ttl == 60
      }).to_not be_nil

      expect(a_records.detect { |a|
        a.host == "test.example.com." && a.address == "10.1.0.1" && a.ttl == 3600
      }).to_not be_nil

      expect(a_records.detect { |a|
        a.host == "www.test.example.com." && a.address == "10.1.0.2" && a.ttl == 3600
      }).to_not be_nil
    end

    it "should build the correct CAA records" do
      zone = DNS::Zonefile.load(@zonefile)
      caa_records = zone.records_of DNS::Zonefile::CAA
      expect(caa_records.size).to eq(7)

      expect(caa_records.detect { |caa|
        caa.host == "example.com." && caa.flags == 0 && caa.tag == "issue" && caa.value == "\"letsencrypt.org\""
      }).to_not be_nil

      expect(caa_records.detect { |caa|
        caa.host == "issuewild.example.com." && caa.flags == 0 && caa.tag == "issuewild" && caa.value == "\"comodoca.com\""
      }).to_not be_nil

      expect(caa_records.detect { |caa|
        caa.host == "iodef.example.com." && caa.flags == 0 && caa.tag == "iodef" && caa.value == "\"mailto:example@example.com\""
      }).to_not be_nil
    end

    it "should build the correct CNAME records" do
      zone = DNS::Zonefile.load(@zonefile)
      cname_records = zone.records_of DNS::Zonefile::CNAME
      expect(cname_records.size).to eq(9)

      expect(cname_records.detect { |cname|
        cname.host == "www.example.com." && cname.target == "ns.example.com."
      }).to_not be_nil

      expect(cname_records.detect { |cname|
        cname.host == "wwwtest.example.com." && cname.domainname == "www.example.com."
      }).to_not be_nil

      expect(cname_records.detect { |cname|
        cname.host == "www2.example.com." && cname.domainname == "ns.example.com." && cname.ttl == 86400
      }).to_not be_nil

      expect(cname_records.detect { |cname|
        cname.host == "P229392922.example.com." && cname.domainname == "printer01.ad.example.com." && cname.ttl == 172800
      }).to_not be_nil

      eam_records = cname_records.select { |c| c.host =~ /eam\./ }

      expect(eam_records.length).to eq(5)

      eam_records.each do |cname|
        expect(cname.target).to eq("www.example.com.")
      end

      r = eam_records.group_by { |c| c.ttl }
      expect(r[900].length).to eq(3)
      expect(r[86400].length).to eq(2)
    end

    it "should build the correct MX records" do
      zone = DNS::Zonefile.load(@zonefile)
      mx_records = zone.records_of DNS::Zonefile::MX
      expect(mx_records.length).to eq(8)

      expect(mx_records.detect { |mx|
        mx.host == "example.com." && mx.priority == 10 && mx.exchanger == "mail.example.com."
      }).to_not be_nil

      expect(mx_records.detect { |mx|
        mx.host == "example.com." && mx.priority == 20 && mx.exchange == "mail2.example.com."
      }).to_not be_nil

      expect(mx_records.detect { |mx|
        mx.host == "example.com." && mx.priority == 50 && mx.domainname == "mail3.example.com." && mx.ttl == 86400
      }).to_not be_nil

      expect(mx_records.detect { |mx|
        mx.host == "test.example.com." && mx.priority == 10 && mx.domainname == "mail.example.com." && mx.ttl == 3600
      }).to_not be_nil
    end

    it "should build the correct AAAA records" do
      zone = DNS::Zonefile.load(@zonefile)
      aaaa_records = zone.records_of DNS::Zonefile::AAAA
      expect(aaaa_records.length).to eq(8)

      expect(aaaa_records.detect { |a|
        a.host == "example.com." && a.address == "2001:db8:a::1"
      }).to_not be_nil

      expect(aaaa_records.detect { |a|
        a.host == "ns.example.com." && a.address == "2001:db8:b::1"
      }).to_not be_nil

      expect(aaaa_records.detect { |a|
        a.host == "mail.example.com." && a.address == "2001:db8:c::10.0.0.4" && a.ttl == 86400
      }).to_not be_nil

      expect(aaaa_records.detect { |a|
        a.host == "with-age-aaaa.example.com." && a.address == "10.0.0.8" && a.ttl == 60
      }).to_not be_nil
    end

    it "should build the correct NAPTR records" do
      zone = DNS::Zonefile.load(@zonefile)
      naptr_records = zone.records_of DNS::Zonefile::NAPTR
      expect(naptr_records.length).to eq(6)

      expect(naptr_records.detect { |r|
        r.host == "sip.example.com." && r.data == '100 10 "U" "E2U+sip" "!^.*$!sip:cs@example.com!i" .'
      }).to_not be_nil

      expect(naptr_records.detect { |r|
        r.host == "sip2.example.com." && r.data == '100 10 "" "" "/urn:cid:.+@([^\\.]+\\.)(.*)$/\\2/i" .' && r.ttl == 86400
      }).to_not be_nil
    end

    it "should build the correct SRV records" do
      zone = DNS::Zonefile.load(@zonefile)
      srv_records = zone.records_of DNS::Zonefile::SRV
      expect(srv_records.length).to eq(7)

      expect(srv_records.detect { |r|
        r.host == "_xmpp-server._tcp.example.com." && r.priority == 5 && r.weight == 0 && r.port == 5269 && r.target == "xmpp-server.l.google.com." && r.ttl == 86400
      }).to_not be_nil

      expect(srv_records.detect { |r|
        r.host == "_ldap._tcp.pupy._sites.dc._msdcs.example.com." && r.priority == 0 && r.weight == 100 && r.port == 389 && r.target == "host01.ad.example.com." && r.ttl == 600
      }).to_not be_nil

      eam_records = srv_records.select { |s| s.host =~ /eam\./ }
      expect(eam_records.length).to eq(5)
      eam_records.each do |srv|
        expect(srv.target).to eq("www.example.com.")
        expect(srv.priority).to eq(5)
        expect(srv.port).to eq(5269)
        expect(srv.weight).to eq(0)
      end

      r = eam_records.group_by { |c| c.ttl }
      expect(r[900].length).to eq(3)
      expect(r[86400].length).to eq(2)
    end

    it "should build the correct SSHFP records" do
      zone = DNS::Zonefile.load(@zonefile)
      sshfp_records = zone.records_of DNS::Zonefile::SSHFP
      expect(sshfp_records.size).to eq(5)

      expect(sshfp_records.detect { |r|
        r.host == "sshfp.example.com." && r.alg == 4 && r.fptype = 2 && r.fp == "9e:1a:5e:27:16:4d:2a:13:90:2c:64:41:bd:25:fd:35"
      }).to_not be_nil
    end

    it "should build the correct TLSA records" do
      zone = DNS::Zonefile.load(@zonefile)
      tlsa_records = zone.records_of DNS::Zonefile::TLSA
      expect(tlsa_records.size).to eq(6)

      expect(tlsa_records.detect { |r|
        r.host == "_443._tcp.example.com." && r.usage == 3 && r.selector == 1 && r.matching_type == 1 && r.certificate_data == "2bb183af273adee2e6c7c6c4c3b9a5d8a5a5c5c5c5c5c5c5c5c5c5c5c5c5c5c5"
      }).to_not be_nil

      expect(tlsa_records.detect { |r|
        r.host == "with-ttl.example.com." && r.usage == 3 && r.selector == 1 && r.matching_type == 1 && r.ttl == 60
      }).to_not be_nil

      expect(tlsa_records.detect { |r|
        r.host == "tlsa-spaces.example.com." && r.usage == 3 && r.selector == 1 && r.matching_type == 1 && r.certificate_data == "2bb1 83af 273a dee2 e6c7 c6c4 c3b9 a5d8"
      }).to_not be_nil
    end

    it "should build the correct SVCB records" do
      zone = DNS::Zonefile.load(@zonefile)
      svcb_records = zone.records_of DNS::Zonefile::SVCB
      expect(svcb_records.size).to eq(6)

      expect(svcb_records.detect { |r|
        r.host == "_443._wss.example.com." && r.priority == 1 && r.target_name == "." && r.svcparams == { "alpn" => "h2,h3" }
      }).to_not be_nil

      expect(svcb_records.detect { |r|
        r.host == "svcb-ttl.example.com." && r.priority == 1 && r.target_name == "." && r.svcparams == { "alpn" => "h2,h3" } && r.ttl == 60
      }).to_not be_nil

      expect(svcb_records.detect { |r|
        r.host == "svcb-class.example.com." && r.priority == 1 && r.target_name == "." && r.svcparams == { "alpn" => "h2,h3" }
      }).to_not be_nil

      # AliasMode (priority 0) with target
      expect(svcb_records.detect { |r|
        r.host == "svcb-alias.example.com." && r.priority == 0 && r.target_name == "target.example.com." && r.svcparams == {}
      }).to_not be_nil

      # Flag-style param (no value)
      expect(svcb_records.detect { |r|
        r.host == "svcb-flag.example.com." && r.priority == 1 && r.svcparams == { "alpn" => "h2", "no-default-alpn" => "" }
      }).to_not be_nil

      # Quoted param with comment after
      expect(svcb_records.detect { |r|
        r.host == "svcb-quoted.example.com." && r.priority == 1 && r.svcparams == { "alpn" => "h2", "ech" => "dGVzdA==" }
      }).to_not be_nil
    end

    it "should build the correct HTTPS records" do
      zone = DNS::Zonefile.load(@zonefile)
      https_records = zone.records_of DNS::Zonefile::HTTPS
      expect(https_records.size).to eq(3)

      expect(https_records.detect { |r|
        r.host == "example.com." && r.priority == 1 && r.target_name == "." && r.svcparams == { "alpn" => "h2,h3", "ipv4hint" => "192.0.2.1" } && r.ttl == 3600
      }).to_not be_nil

      expect(https_records.detect { |r|
        r.host == "https-ttl.example.com." && r.priority == 1 && r.target_name == "." && r.svcparams == { "alpn" => "h2,h3" } && r.ttl == 60
      }).to_not be_nil

      # AliasMode (priority 0)
      expect(https_records.detect { |r|
        r.host == "https-alias.example.com." && r.priority == 0 && r.target_name == "cdn.example.com." && r.svcparams == {}
      }).to_not be_nil
    end

    it "should build the correct TXT records" do
      zone = DNS::Zonefile.load(@zonefile)
      txt_records = zone.records_of DNS::Zonefile::TXT
      expect(txt_records.size).to eq(17)

      expect(txt_records.detect { |r|
        r.host == "_domainkey.example.com." && r.data == '"v=DKIM1\;g=*\;k=rsa\; p=4tkw1bbkfa0ahfjgnbewr2ttkvahvfmfizowl9s4g0h28io76ndow25snl9iumpcv0jwxr2k"'
      }).to_not be_nil

      expect(txt_records.detect { |r|
        r.host == "with_ms_txt.example.com." && r.data == '"Some text"'
      }).to_not be_nil

      expect(txt_records.detect { |r|
        r.host == "example.com." && r.data == '"some other \"message\" goes here"' && r.ttl == 86400
      }).to_not be_nil

      expect(txt_records.detect { |r|
        r.host == "long.example.com." && r.data == '"a multi-segment TXT record" "usually used for really long TXT records" "since each segment can only span 255 chars"'
      }).to_not be_nil

      expect(txt_records.detect { |r|
        r.host == "unquoted.example.com." && r.data == "some text data"
      }).to_not be_nil

      expect(txt_records.detect { |r|
        r.host == "with-eq.example.com." && r.data == "MS=example"
      }).to_not be_nil

      expect(txt_records.detect { |r|
        r.host == "multiline.example.com." && r.data == "\"A TXT record\nsplit across multiple lines\nwith LF and CRLF line endings\""
      }).to_not be_nil
    end

    it "should build the correct SPF records" do
      zone = DNS::Zonefile.load(@zonefile)
      spf_records = zone.records_of DNS::Zonefile::SPF
      expect(spf_records.length).to eq(5)

      expect(spf_records.detect { |r|
        r.host == "example.com." && r.data == '"v=spf1 a a:other.domain.com ~all"' && r.ttl == 86400
      }).to_not be_nil
    end

    it "should build the correct PTR records" do
      zone = DNS::Zonefile.load(@zonefile)
      ptr_records = zone.records_of DNS::Zonefile::PTR
      expect(ptr_records.length).to eq(5)

      expect(ptr_records.detect { |r|
        r.host == "44.example.com." && r.target == "example.com." && r.ttl == 86400
        r.host == "45.example.com." && r.target == "example.com." && r.ttl == 86400
        r.host == "46.example.com." && r.target == "example.com." && r.ttl == 60
        r.host == "47.example.com." && r.target == "example.com." && r.ttl == 60
      }).to_not be_nil
    end
  end

  describe "parsing SOA with and without TTL and class" do
    it "should parse the SOA record correctly without TTL and class" do
      @zonefile = <<~ZONE
        example.com.	SOA ns0.example.com. hostmaster.example.com. 2006010558 43200 3600 1209600 180
        example.com.	SOA ns0.example.com. hostmaster.example.com. 2006010558 43200 3600 1209600 180
      ZONE
      zone = DNS::Zonefile.load(@zonefile)
      soa = zone.soa
      expect(soa.klass).to eql("IN")
      expect(soa.ttl).to eql(nil)
    end
    it "should parse the SOA record correctly with TTL and class" do
      @zonefile = <<~ZONE
        example.com.	3600 IN SOA ns0.example.com. hostmaster.example.com. 2006010558 43200 3600 1209600 180
        example.com.	3600 IN SOA ns0.example.com. hostmaster.example.com. 2006010558 43200 3600 1209600 180
      ZONE
      zone = DNS::Zonefile.load(@zonefile)
      soa = zone.soa
      expect(soa.klass).to eql("IN")
      expect(soa.ttl).to eql(3600)
    end
    it "should parse the SOA record correctly with class and TTL" do
      @zonefile = <<~ZONE
        example.com.	IN 3600 SOA ns0.example.com. hostmaster.example.com. 2006010558 43200 3600 1209600 180
        example.com.	IN 3600 SOA ns0.example.com. hostmaster.example.com. 2006010558 43200 3600 1209600 180
      ZONE
      zone = DNS::Zonefile.load(@zonefile)
      soa = zone.soa
      expect(soa.klass).to eql("IN")
      expect(soa.ttl).to eql(3600)
    end
    it "should parse the SOA record correctly with class" do
      @zonefile = "example.com.	IN SOA ns0.example.com. hostmaster.example.com. 2006010558 43200 3600 1209600 180"
      zone = DNS::Zonefile.load(@zonefile)
      soa = zone.soa
      expect(soa.klass).to eql("IN")
      expect(soa.ttl).to eql(nil)
    end
    it "should parse the SOA record correctly with TTL" do
      @zonefile = "example.com.	3600 SOA ns0.example.com. hostmaster.example.com. 2006010558 43200 3600 1209600 180"
      zone = DNS::Zonefile.load(@zonefile)
      soa = zone.soa
      expect(soa.klass).to eql("IN")
      expect(soa.ttl).to eql(3600)
    end

    it "should parse the SOA record with RP missing trailing dot" do
      @zonefile = "example.com.	3600 SOA ns0.example.com. hostmaster.example.com 2006010558 43200 3600 1209600 180"
      zone = DNS::Zonefile.load(@zonefile)
      soa = zone.soa
      expect(soa.klass).to eql("IN")
      expect(soa.ttl).to eql(3600)
    end
  end

  describe "parsing an SOA without parens" do
    before(:each) do
      @zonefile = <<~ZONE
        example.com.	86400	IN	SOA	ns0.example.com. hostmaster.example.com. 2006010558 43200 3600 1209600 180
        example.com.    3600    IN      A       1.2.3.4
        example.com.	86400	IN	SOA	ns0.example.com. hostmaster.example.com. 2006010558 43200 3600 1209600 180
        
      ZONE
    end

    it "should parse the SOA record correctly" do
      zone = DNS::Zonefile.load(@zonefile)
      soa = zone.soa
      expect(soa.klass).to eql("IN")
      expect(soa.ttl).to eql(86400)
      expect(soa.nameserver).to eql("ns0.example.com.")
      expect(soa.responsible_party).to eql("hostmaster.example.com.")
      expect(soa.serial).to eql(2006010558)
      expect(soa.refresh_time).to eql(43200)
      expect(soa.retry_time).to eql(3600)
      expect(soa.expiry_time).to eql(1209600)
      expect(soa.nxttl).to eql(180)
    end
  end

  describe "parsing an SOA with responsible party in the parens" do
    before(:each) do
      @zonefile = <<~ZONE
        @             IN  SOA  ns.domain.example.com. (
                      john.example.com 
                      2007120710 ; serial number of this zone file
                      1d         ; slave refresh (1 day)
                      1d         ; slave retry time in case of a problem (1 day)
                      4W         ; slave expiration time (4 weeks)
                      3600       ; minimum caching time in case of failed lookups (1 hour)
                      )
      ZONE
    end

    it "should parse the SOA record correctly" do
      zone = DNS::Zonefile.load(@zonefile)
      soa = zone.soa
      expect(soa.klass).to eql("IN")
      expect(soa.nameserver).to eql("ns.domain.example.com.")
      expect(soa.responsible_party).to eql("john.example.com.")
    end
  end

  describe "parsing an SOA with responsible party and a comment in the parens" do
    before(:each) do
      @zonefile = <<~ZONE
        @             IN  SOA  ns.domain.example.com. (
                      john.example.com ; comment
                      2007120710 ; serial number of this zone file
                      1d         ; slave refresh (1 day)
                      1d         ; slave retry time in case of a problem (1 day)
                      4W         ; slave expiration time (4 weeks)
                      3600       ; minimum caching time in case of failed lookups (1 hour)
                      )
      ZONE
    end

    it "should parse the SOA record correctly" do
      zone = DNS::Zonefile.load(@zonefile)
      soa = zone.soa
      expect(soa.klass).to eql("IN")
      expect(soa.nameserver).to eql("ns.domain.example.com.")
      expect(soa.responsible_party).to eql("john.example.com.")
    end
  end

  describe "parsing an SOA with just . for responsible party" do
    before(:each) do
      @zonefile = <<~ZONE
        @             IN  SOA  ns.domain.example.com. . (
                      2007120710 ; serial number of this zone file
                      1d         ; slave refresh (1 day)
                      1d         ; slave retry time in case of a problem (1 day)
                      4W         ; slave expiration time (4 weeks)
                      3600       ; minimum caching time in case of failed lookups (1 hour)
                      )
      ZONE
    end

    it "should parse the SOA record correctly" do
      zone = DNS::Zonefile.load(@zonefile)
      soa = zone.soa
      expect(soa.klass).to eql("IN")
      expect(soa.nameserver).to eql("ns.domain.example.com.")
      expect(soa.responsible_party).to eql(".")
    end
  end

  describe "parsing an ORIGIN of ." do
    before do
      @zonefile = <<~ZONE
              ; Hi! I'm an example zonefile.
        ; $ORIGIN .
        $TTL 86400; expire in 1 day.
        example.com   IN  SOA  ns.example.com. hostmaster.example.com. (
                      2007120710 ; serial number of this zone file
                      1d         ; refresh (1 day)
                      1d         ; retry time in case of a problem (1 day)
                      4W         ; expiration time (4 weeks)
                      3600       ; minimum caching time in case of failed lookups (1 hour)
                      )
        example.com            A     10.1.0.1
      ZONE
    end

    it "should parse the zone correctly" do
      zone = DNS::Zonefile.load(@zonefile)
      a_record = zone.records_of(DNS::Zonefile::A).first
      expect(a_record.host).to eq("example.com.")
    end
  end

  # RFC 1035, sections 3.3 and 5.1. See issue #28.
  describe "parsing character-strings" do
    def zone_with(rdata, type: "TXT")
      <<~ZONE.b + "a IN #{type} ".b + rdata.b + "\nb IN A 10.0.0.1\n".b
        $ORIGIN example.com.
        $TTL 1h
        @ IN SOA ns.example.com. admin.example.com. ( 1 1d 1d 4w 1h )
      ZONE
    end

    def data_for(rdata, type: "TXT", encoding: Encoding::UTF_8)
      zone = DNS::Zonefile.load(zone_with(rdata, type: type).force_encoding(encoding))
      # The record that follows must stay a separate record.
      expect(zone.records_of(DNS::Zonefile::A).map(&:host)).to eq(["b.example.com."])
      zone.records_of(DNS::Zonefile.const_get(type)).first.data
    end

    describe "unquoted" do
      ((33..126).map(&:chr) - ['"', "(", ")", ";", "\\"]).each do |char|
        it "should accept #{char} at each position" do
          expect(data_for("#{char}x#{char}y#{char}")).to eq("#{char}x#{char}y#{char}")
        end
      end

      {
        "an escaped semicolon" => 'a\;b',
        "an escaped quote" => 'a\"b',
        "an escaped backslash" => 'a\\\\b',
        "escaped parentheses" => 'a\(b\)',
        "an escaped space" => 'a\ b',
        "a decimal escape" => 'a\200b',
        "UTF-8 text" => "café",
        "more than one string" => 'a/b+c {d} "e f" g!'
      }.each do |name, rdata|
        it "should accept #{name}" do
          expect(data_for(rdata)).to eq(rdata)
        end
      end

      it "should accept octets that are not ASCII in a binary string" do
        expect(data_for("a\xFFb", encoding: Encoding::BINARY)).to eq("a\xFFb".b)
      end

      it "should end the string at a comment" do
        expect(data_for("a/b;comment")).to eq("a/b")
        expect(data_for("a/b ; comment")).to eq("a/b")
      end

      it "should accept a string in parentheses" do
        expect(data_for("(a/b)")).to eq("a/b")
      end

      it "should accept special characters in SPF data" do
        expect(data_for("v=spf1 ip4:10.0.0.0/8 +mx ?all", type: "SPF")).to eq("v=spf1 ip4:10.0.0.0/8 +mx ?all")
      end

      it "should reject special characters that have no escape" do
        ['a"b', "a(b", "a)b"].each do |rdata|
          expect { data_for(rdata) }.to raise_error(DNS::Zonefile::ParsingError)
        end
      end
    end

    describe "quoted" do
      it "should accept special characters" do
        expect(data_for('"a!{}|;()b"')).to eq('"a!{}|;()b"')
      end

      it "should accept an empty string" do
        expect(data_for('""')).to eq('""')
      end

      it "should accept an escaped backslash before the closing quote" do
        expect(data_for('"a\\\\"')).to eq('"a\\\\"')
        expect(data_for('"a\\\\" "b"')).to eq('"a\\\\" "b"')
      end
    end

    # RFC 3597, section 5: the token \# at the start of the data shows that the
    # data is in the generic format. The parser does not support this format.
    describe "generic data" do
      %w[TXT SPF].each do |type|
        ['\# 4 03616263', '(\# 4 03616263)', '( \# 4 03616263 )', "\\#\t4 03616263", '\# 0', '\#'].each do |rdata|
          it "should reject #{rdata.inspect} in #{type} data" do
            expect { data_for(rdata, type: type) }.to raise_error(DNS::Zonefile::ParsingError)
          end
        end
      end

      ['\#a', 'a\#', 'a \# 4', '"\#" 4', '# 4'].each do |rdata|
        it "should accept #{rdata.inspect} as text" do
          expect(data_for(rdata)).to eq(rdata)
        end
      end
    end

    describe "a backslash before a line break" do
      {"LF" => "\n", "CRLF" => "\r\n"}.each do |name, line_break|
        rdata = "\"abc\\#{line_break}def\""

        it "should be accepted in quoted TXT data with #{name}" do
          expect(data_for(rdata)).to eq(rdata)
        end

        it "should be accepted in quoted SPF data with #{name}" do
          expect(data_for(rdata, type: "SPF")).to eq(rdata)
        end

        it "should be accepted in a quoted CAA value with #{name}" do
          zone = DNS::Zonefile.load(zone_with("0 issue #{rdata}", type: "CAA").force_encoding(Encoding::UTF_8))
          expect(zone.records_of(DNS::Zonefile::CAA).first.value).to eq(rdata)
          expect(zone.records_of(DNS::Zonefile::A).map(&:host)).to eq(["b.example.com."])
        end

        it "should be rejected in unquoted data with #{name}" do
          expect { data_for("abc\\#{line_break}def") }.to raise_error(DNS::Zonefile::ParsingError)
        end
      end
    end

    # Each terminal match copies the remaining input. If the input is not pure
    # ASCII, one match for each character makes the parser very slow.
    describe "number of terminal matches" do
      def terminal_matches_for(rdata)
        count = 0
        allow_any_instance_of(ZonefileParser).to receive(:has_terminal?).and_wrap_original do |original, *args|
          count += 1
          original.call(*args)
        end
        data_for(rdata)
        count
      end

      {"unquoted" => "", "quoted" => '"'}.each do |name, quote|
        it "should not increase with the length of #{name} data" do
          short = terminal_matches_for("#{quote}#{"a" * 10}#{quote}")
          long = terminal_matches_for("#{quote}#{"a" * 250}#{quote}")
          expect(short).to be > 0
          expect(long).to eq(short)
        end
      end
    end

    it "should reject an incorrect decimal escape" do
      ['a\256b', 'a\999b', 'a\1b', '"a\256b"', '"a\1b"'].each do |rdata|
        expect { data_for(rdata) }.to raise_error(DNS::Zonefile::ParsingError)
      end
    end

    describe "length" do
      {
        "unquoted" => ["", ""],
        "quoted" => ['"', '"']
      }.each do |name, (open, close)|
        it "should accept 255 octets in #{name} data" do
          rdata = "#{open}#{"a" * 255}#{close}"
          expect(data_for(rdata)).to eq(rdata)
        end

        it "should reject 256 octets in #{name} data" do
          expect { data_for("#{open}#{"a" * 256}#{close}") }
            .to raise_error(DNS::Zonefile::ParsingError, /line 4.*256 octets.*255/)
        end

        it "should count an escape as one octet in #{name} data" do
          rdata = "#{open}#{'\200' * 200}#{'\;' * 55}#{close}"
          expect(data_for(rdata)).to eq(rdata)
          expect { data_for("#{open}#{'\200' * 256}#{close}") }.to raise_error(DNS::Zonefile::ParsingError)
        end

        it "should count octets and not characters in #{name} data" do
          expect { data_for("#{open}#{"é" * 128}#{close}") }.to raise_error(DNS::Zonefile::ParsingError)
        end
      end

      it "should apply the limit to each string and not to the record" do
        rdata = "\"#{"a" * 255}\" \"#{"b" * 255}\""
        expect(data_for(rdata)).to eq(rdata)
      end

      it "should reject a long string that is not the first string" do
        expect { data_for("\"a\" \"#{"b" * 256}\"") }.to raise_error(DNS::Zonefile::ParsingError)
      end

      it "should apply the limit to SPF data" do
        expect { data_for("\"#{"a" * 256}\"", type: "SPF") }.to raise_error(DNS::Zonefile::ParsingError)
      end
    end

    # RFC 8659, section 4.1.1. The 255-octet limit does not apply to a CAA value.
    describe "in a CAA value" do
      def caa_value_for(value)
        DNS::Zonefile.load(zone_with("0 issue #{value}", type: "CAA").force_encoding("UTF-8"))
          .records_of(DNS::Zonefile::CAA).first.value
      end

      it "should accept unquoted special characters" do
        expect(caa_value_for("https://ca.example/?a=b")).to eq("https://ca.example/?a=b")
      end

      it "should accept more than 255 octets" do
        value = "\"#{"a" * 300}\""
        expect(caa_value_for(value)).to eq(value)
      end
    end
  end
end
