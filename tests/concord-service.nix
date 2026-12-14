{ pkgs, concordModule }:

pkgs.testers.runNixOSTest {
  name = "concord-service";
  requiredFeatures.kvm = false;

  nodes.machine =
    { pkgs, ... }:
    {
      imports = [ concordModule ];
      environment.systemPackages = [ pkgs.curl ];

      services.concord = {
        enable = true;
        configFile = "/etc/concord-test.yaml";
      };
      environment.etc."concord-test.yaml" = {
        mode = "0400";
        text = ''
          mixed-port: 7890
          allow-lan: false
          rules:
            - MATCH,DIRECT
        '';
      };

      services.nginx = {
        enable = true;
        virtualHosts.localhost.locations."/".return = "200 'Concord test origin'";
      };
    };

  nodes.tun = {
    imports = [ concordModule ];
    services.resolved.enable = true;
    services.concord = {
      enable = true;
      tunMode = true;
      configFile = "/etc/concord-tun.yaml";
    };
    environment.etc."concord-tun.yaml".text = ''
      tun:
        enable: true
        device: tun-concord
        auto-route: true
        auto-detect-interface: true
        dns-hijack: ["any:53"]
      dns:
        enable: true
        enhanced-mode: redir-host
      hosts:
        probe.example.org: 192.0.2.42
      rules:
        - MATCH,DIRECT
    '';
  };

  testScript = ''
    start_all()
    machine.wait_for_unit("nginx.service")
    machine.wait_for_unit("concord.service")
    machine.wait_for_open_port(7890)
    machine.succeed("grep -Eq '^CapEff:[[:space:]]+0+$' /proc/$(systemctl show -p MainPID --value concord)/status")
    machine.succeed("test $(stat -c %a /etc/concord-test.yaml) = 400")
    machine.succeed("test $(stat -Lc %a /var/lib/concord) = 700")
    machine.succeed("test $(stat -c %a /var/lib/concord/config.yaml) = 600")
    machine.succeed("env -u NO_PROXY -u no_proxy curl --fail --max-time 10 --proxy http://127.0.0.1:7890 http://127.0.0.1/")

    machine.succeed("sed -i 's/7890/7891/' /etc/concord-test.yaml")
    machine.systemctl("restart concord.service")
    machine.wait_for_open_port(7891)
    machine.succeed("test $(stat -c %a /var/lib/concord/config.yaml) = 600")
    machine.succeed("grep -qx 'mixed-port: 7891' /var/lib/concord/config.yaml")
    machine.succeed("env -u NO_PROXY -u no_proxy curl --fail --max-time 10 --proxy socks5://127.0.0.1:7891 http://127.0.0.1/")

    tun.wait_for_unit("concord.service")
    tun.wait_until_succeeds("ip link show tun-concord", timeout=30)
    tun.succeed("grep -Eq '^CapEff:[[:space:]]+0*1000$' /proc/$(systemctl show -p MainPID --value concord)/status")
    tun.wait_until_succeeds("ip rule show | grep 'lookup 2022'", timeout=20)
    tun.wait_until_succeeds("ip route get 192.0.2.42 | grep 'dev tun-concord'", timeout=20)
    tun.wait_until_succeeds("resolvectl domain tun-concord | grep -F '~.'", timeout=20)
    tun.wait_until_succeeds("resolvectl dns tun-concord | grep -F 198.18.0.", timeout=20)
    # Only Concord knows this answer. Use the normal resolver without forcing a link.
    tun.succeed("resolvectl query -4 probe.example.org | grep -F 192.0.2.42")
    tun.succeed("test $(cat /sys/class/net/tun-concord/statistics/tx_packets) -gt 0")
    tun.systemctl("stop concord.service")
    tun.fail("ip link show tun-concord")
    tun.fail("ip rule show | grep 'lookup 2022'")
    tun.fail("ip route show table all | grep 'dev tun-concord'")
  '';
}
