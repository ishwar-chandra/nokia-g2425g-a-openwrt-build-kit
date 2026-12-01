#!/bin/sh
# Configure OpenWrt on Nokia G-2425G-A as a 5 GHz WDS Wireless Repeater (no LAN cable)
# Run this ON THE ROUTER over SSH after OpenWrt boots.
# Edit the 4 variables below to match your main OpenWrt router first!

UPSTREAM_SSID="YOUR_MAIN_5GHZ_SSID"
UPSTREAM_KEY="YOUR_MAIN_WIFI_PASSWORD"
REPEATER_IP="192.168.1.2"          # Free static IP on your main router's subnet
MAIN_ROUTER_IP="192.168.1.1"       # Your main router's LAN IP
WIFI_RADIO="radio1"                # Verify with `uci show wireless` (usually radio1 = 5 GHz MT7613)

echo "Configuring LAN bridge as static Dumb AP / WDS Repeater ($REPEATER_IP)..."
uci set network.lan.ipaddr="$REPEATER_IP"
uci set network.lan.gateway="$MAIN_ROUTER_IP"
uci add_list network.lan.dns="$MAIN_ROUTER_IP"

# Disable local DHCP & IPv6 RA so your main router assigns all IPs
uci set dhcp.lan.ignore='1'
uci set dhcp.lan.ra='disabled'
uci set dhcp.lan.dhcpv6='disabled'

# Configure 5 GHz WDS Client (STA) interface linked to br-lan
uci set wireless.${WIFI_RADIO}.disabled='0'
uci set wireless.wds_client=wifi-iface
uci set wireless.wds_client.device="$WIFI_RADIO"
uci set wireless.wds_client.network='lan'
uci set wireless.wds_client.mode='sta'
uci set wireless.wds_client.wds='1'
uci set wireless.wds_client.ssid="$UPSTREAM_SSID"
uci set wireless.wds_client.encryption='psk2'
uci set wireless.wds_client.key="$UPSTREAM_KEY"

uci commit network
uci commit dhcp
uci commit wireless

/etc/init.d/dnsmasq disable
/etc/init.d/dnsmasq stop
/etc/init.d/odhcpd disable
/etc/init.d/odhcpd stop
/etc/init.d/firewall disable
/etc/init.d/firewall stop

echo "Applying network and Wi-Fi changes... Reconnect at http://$REPEATER_IP"
/etc/init.d/network reload
wifi reload
