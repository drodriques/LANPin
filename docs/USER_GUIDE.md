# LANPin user guide

## Network and Metro status

LANPin displays the Mac's current Wi-Fi network, IPv4 address and configuration mode. If macOS hides the network name, use **Allow Wi-Fi Name Access** and allow Location Services for LANPin. If you previously denied it, check **System Settings → Privacy & Security → Location Services**. The app uses Wi-Fi identity locally to recognize the saved access point.

**Running** means a request from the Mac to its Wi-Fi address received Metro's expected status response. It does not check reachability from another device. For a phone test, visit `http://<Mac-Wi-Fi-IP>:8082/status` on the iPhone. If necessary, check that Metro is listening on the Wi-Fi interface, the firewall permits the connection, and both devices can reach each other on the same network.

## Apply a fixed IP

1. On the home network, set aside an IPv4 address for this Mac in your router. Use an address the router reserves for this Mac or one explicitly excluded from automatic assignment and unused by other devices.
2. With the Mac still on **Using DHCP**, open **Configure Home Network & Metro…** and choose **Use Current Wi-Fi as Home**. Confirm the address, subnet mask and router. Change the proposed address if your router set aside a different one, then save.
3. Turn on **Use fixed IP at home**, confirm the change, and approve macOS's authorization prompt if shown. Confirm the Wi-Fi IPv4 field shows the intended address, then test Metro from the phone.

LANPin saves the Wi-Fi service's current IPv4 configuration, then changes **Configure IPv4** from **Using DHCP** to **Manually**. It sets **IP Address**, **Subnet Mask**, and **Router** to the values in your saved home profile. The router reservation in step 1 is configured separately on your router.

The toggle uses the SSID, access point identifier and macOS Wi-Fi service together. Another access point on a mesh network can have the same name. LANPin treats that as a different access point. This first version controls the Wi-Fi service only.

Manual IPv4 may stop receiving DNS servers from the router. If IP URLs work but domain names fail, restore DHCP or configure your network's DNS settings in macOS. LANPin leaves DNS settings alone.

## Restore DHCP and travel

Turn off the toggle or click **Restore Automatic (DHCP)**. LANPin restores the Wi-Fi service's saved IPv4 configuration, including **Using DHCP** and any previously configured **DHCP Client ID**. The current network's DHCP server then supplies the IP address, subnet mask, and router address. The assigned IP can differ from the one you had before. Confirm the IPv4 mode shows **DHCP**.

Restore before quitting or leaving home. While the app is running, it also attempts a restore when it can no longer verify the saved access point. That attempt requires valid macOS authorization. If it fails, the menu offers manual restore. Forced quits, shutdowns and sleep can prevent automatic restoration.

To recover without LANPin, open **System Settings → Network → Wi-Fi → Details → TCP/IP**, set **Configure IPv4** to **Using DHCP**, then click **OK**. Renew the DHCP lease or reconnect if necessary. If you use a DHCP client ID, re-enter it if needed. Reopen LANPin and choose **Restore Automatic (DHCP)** to clear its pending restore after macOS is back on DHCP.

When visiting family, LANPin shows the current Wi-Fi IPv4 address and uses it for the Metro URL. It only applies fixed settings after you explicitly turn on the toggle at the saved home access point.
