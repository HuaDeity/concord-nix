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

  testScript = ''
    machine.wait_for_unit("nginx.service")
    machine.wait_for_unit("concord.service")
    machine.wait_for_open_port(7890)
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
  '';
}
