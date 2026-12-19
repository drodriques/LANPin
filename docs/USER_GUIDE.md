# LANPin user guide

## Network and Metro status

LANPin opens in read-only mode. It displays the Mac's current Wi-Fi network, IPv4 address and configuration mode without changing Wi-Fi settings, even if a restore is pending from a previous session. In DHCP mode, the **DHCP lease** row shows whether macOS has a usable IPv4 address from DHCP. If macOS hides the network name, use **Allow Wi-Fi Name Access** and allow Location Services for LANPin. If you previously denied it, check **System Settings → Privacy & Security → Location Services**. The app uses Wi-Fi identity locally to recognize the saved access point.

**Running** means a request from the Mac to its Wi-Fi address received Metro's expected status response. It does not check reachability from another device. For a phone test, visit `http://<Mac-Wi-Fi-IP>:8082/status` on the iPhone. If necessary, check that Metro is listening on the Wi-Fi interface, the firewall permits the connection, and both devices can reach each other on the same network.

## Apply a fixed IP

Fixed-IP setup requires working DHCP on your home Wi-Fi network. Before configuring LANPin, connect with **Configure IPv4** set to **Using DHCP** and wait for an active DHCP lease with a usable IPv4 address, subnet mask, and router address. If **Use fixed IP at home** is disabled, read the message below it. LANPin explains when it needs Wi-Fi name access, a lease, a saved home profile, or a connection to the saved access point.

1. Set aside an IPv4 address for this Mac. A **DHCP reservation is optional**. You can also use an address explicitly excluded from automatic assignment and unused by other devices.
2. With the Mac still on **Using DHCP**, open **Configure Home Network & Metro…** and choose **Use Current Wi-Fi as Home**. Confirm the address, subnet mask and router. Change the proposed address if your router set aside a different one, then save.
3. Turn on **Use fixed IP at home**, confirm the change, and approve macOS's authorization prompt if shown. Confirm the Wi-Fi IPv4 field shows the intended address, then test Metro from the phone.

LANPin saves the Wi-Fi service's current IPv4 configuration, then changes **Configure IPv4** from **Using DHCP** to **Manually**. It sets **IP Address**, **Subnet Mask**, and **Router** to the values in your saved home profile. If you use a reservation, configure it separately on your router.

The toggle uses the SSID, access point identifier and macOS Wi-Fi service together. Another access point on a mesh network can have the same name. LANPin treats that as a different access point. This first version controls the Wi-Fi service only.

Manual IPv4 may stop receiving DNS servers from the router. If IP URLs work but domain names fail, restore DHCP or configure your network's DNS settings in macOS. LANPin leaves DNS settings alone.

## Restore DHCP and travel

Turn off the toggle or click **Restore Automatic (DHCP)**. LANPin restores the Wi-Fi service's saved IPv4 configuration, including **Using DHCP** and any previously configured **DHCP Client ID**. LANPin reports when automatic IPv4 is enabled and separately reports whether DHCP has supplied an address. If the Mac is still waiting after about 15 seconds, the menu reports that no DHCP address has been received yet and keeps checking. Restoring **Using DHCP** does not guarantee a lease, and the assigned address may differ from the previous one. If no address appears, try reconnecting to Wi-Fi or renewing the lease in System Settings.

Restore before quitting or leaving home. After you enable fixed IP in the current session, LANPin also attempts a restore when it can no longer verify the saved access point. If LANPin opens with a pending restore from an earlier session, choose **Restore Automatic (DHCP)** to recover. That attempt requires valid macOS authorization. If it fails, the menu offers manual restore. Forced quits, shutdowns and sleep can prevent automatic restoration.

To recover without LANPin, open **System Settings → Network → Wi-Fi → Details → TCP/IP**, set **Configure IPv4** to **Using DHCP**, then click **OK**. Renew the DHCP lease or reconnect if necessary. If you use a DHCP client ID, re-enter it if needed. Reopen LANPin and choose **Restore Automatic (DHCP)** to clear its pending restore after macOS is back on DHCP.

When visiting family, LANPin shows the current Wi-Fi IPv4 address and uses it for the Metro URL. It only applies fixed settings after you explicitly turn on the toggle at the saved home access point.
