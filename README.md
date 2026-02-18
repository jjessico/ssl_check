# SSL/TLS Connection Diagnostic Tool

A comprehensive bash script for diagnosing SSL/TLS connection issues. This tool establishes an SSL connection to a given hostname and displays detailed information useful for diagnosing TCP and TLS negotiation issues.

## Features

- DNS resolution (A and AAAA records)
- TCP connectivity testing
- Network path tracing (traceroute)
- SSL/TLS handshake verification
- Certificate information and validation
- Certificate expiration checking
- Supported TLS versions detection
- Certificate chain analysis
- OCSP stapling verification
- Common issues detection (SNI, HTTP to HTTPS redirects)

## Requirements

- `bash`
- `openssl`
- `dig`
- `traceroute`
- `curl` (optional, for HTTP redirect checking)

## Usage

```bash
./ssl-diag.sh <hostname> [port]
```

**Parameters:**
- `hostname` - The fully qualified domain name (FQDN) to test (required)
- `port` - The port number (optional, defaults to 443)

## Example

```bash
./ssl-diag.sh sip.pstnhub.microsoft.com 5061
```

### Example Output

```
╔════════════════════════════════════════╗
║   SSL/TLS Connection Diagnostics       ║
╔════════════════════════════════════════╗
Target: sip.pstnhub.microsoft.com:5061
Timestamp: 2026-02-18 13:07:04 EST

========================================
1. DNS RESOLUTION
========================================
✓ DNS resolution successful
  → sip.pstnhub.trafficmanager.net.
  → sip-du-a-usea.eastus.cloudapp.azure.com.
  → 52.114.132.46
ℹ IPv6 addresses found:
  → sip.pstnhub.trafficmanager.net.
  → sip-du-a-usea.eastus.cloudapp.azure.com.

========================================
2. TCP CONNECTIVITY
========================================
ℹ Testing TCP connection to sip.pstnhub.microsoft.com:5061...
✓ TCP connection successful
ℹ Connection time: 117ms

========================================
3. NETWORK PATH (TRACEROUTE)
========================================
ℹ Tracing route to sip.pstnhub.microsoft.com...
traceroute to sip-du-a-usea.eastus.cloudapp.azure.com (52.114.132.46), 10 hops max, 40 byte packets
 1  192.168.x.x (192.168.x.x)  2.590 ms  3.429 ms  3.862 ms
 2  10.x.x.x (10.x.x.x)  45.120 ms
    10.x.x.x (10.x.x.x)  757.736 ms
    10.x.x.x (10.x.x.x)  147.343 ms
 3  po-305-322-rur202.s3ndigital.ga.atlanta.comcast.net (96.x.x.x)  122.868 ms
    po-305-321-rur201.s3ndigital.ga.atlanta.comcast.net (96.x.x.x)  200.044 ms
    po-305-322-rur202.s3ndigital.ga.atlanta.comcast.net (96.x.x.x)  262.116 ms
 4  bundle-2018-tcr03.s3ndigital.ga.atlanta.comcast.net (96.x.x.x)  152.177 ms
    bundle-2023-tcr04.s3ndigital.ga.atlanta.comcast.net (96.x.x.x)  358.216 ms
    bundle-2017-tcr02.s3ndigital.ga.atlanta.comcast.net (96.x.x.x)  27.497 ms
 5  bundle-2097-ccr101.s3ndigital.ga.atlanta.comcast.net (68.x.x.x)  501.538 ms

========================================
4. SSL/TLS HANDSHAKE
========================================
ℹ Attempting SSL/TLS connection...
✓ SSL/TLS handshake successful

========================================
5. CERTIFICATE DETAILS
========================================
ℹ Subject: C=US, ST=WA, L=Redmond, O=Microsoft Corporation, CN=sip.pstnhub.microsoft.com
ℹ Issuer: C=US, O=Microsoft Corporation, CN=Microsoft Azure RSA TLS Issuing CA 07
ℹ Valid from: Sep  5 10:36:05 2025 GMT
ℹ Valid until: Aug 25 23:59:59 2026 GMT
✓ Certificate valid for 188 days
ℹ Subject Alternative Names:
  → sip.pstnhub.microsoft.com
  → sip2.pstnhub.microsoft.com
  → sip3.pstnhub.microsoft.com
  → sip-du-a-as.pstnhub.microsoft.com
  → sip-du-a-eu.pstnhub.microsoft.com
  → sip-du-a-us.pstnhub.microsoft.com
  → sip-du-a-au.pstnhub.microsoft.com
  → sip-us.gcs.pstnhub.microsoft.com
  → sip-eu.gcs.pstnhub.microsoft.com
  → sip-as.gcs.pstnhub.microsoft.com
  → sip-au.gcs.pstnhub.microsoft.com
  → sip.gcs.pstnhub.microsoft.com
  → *.ipv6.pstnhub.microsoft.com
ℹ Hostname validation:
✓ Certificate is valid for sip.pstnhub.microsoft.com

========================================
6. SUPPORTED TLS VERSIONS
========================================
ℹ SSL3: Not supported
ℹ TLS1: Not supported
ℹ TLS1.1: Not supported
✓ TLS1.2: Supported
✓ TLS1.3: Supported

========================================
7. CERTIFICATE CHAIN
========================================
ℹ Certificate chain validation:
ℹ Chain depth: 2 certificate(s)
  0 s:C=US, ST=WA, L=Redmond, O=Microsoft Corporation, CN=sip.pstnhub.microsoft.com
  1 s:C=US, O=Microsoft Corporation, CN=Microsoft Azure RSA TLS Issuing CA 07

========================================
8. OCSP STAPLING
========================================
✓ OCSP stapling is enabled

========================================
9. COMMON ISSUES CHECK
========================================
ℹ SNI (Server Name Indication) is required for this host

========================================
10. SUMMARY
========================================
✓ No errors detected

Diagnostic complete!
```

## Output Information

The tool provides the following diagnostic information:

1. **DNS Resolution** - Verifies the hostname resolves correctly and displays all IP addresses
2. **TCP Connectivity** - Tests basic TCP connection and measures connection time
3. **Network Path** - Shows the route packets take to reach the destination
4. **SSL/TLS Handshake** - Verifies successful SSL/TLS negotiation and displays protocol/cipher info
5. **Certificate Details** - Shows certificate subject, issuer, validity dates, and SANs
6. **Supported TLS Versions** - Tests which TLS versions the server supports
7. **Certificate Chain** - Displays the certificate chain depth and hierarchy
8. **OCSP Stapling** - Checks if OCSP stapling is enabled
9. **Common Issues** - Checks for SNI requirements and HTTP to HTTPS redirects
10. **Summary** - Provides a final summary of any errors or warnings

## Exit Codes

- `0` - Success (certificate is valid and no errors detected)
- `1` - Failure (DNS resolution failed, TCP connection failed, or certificate validation issues)

## License

This project is open source and available for use.
