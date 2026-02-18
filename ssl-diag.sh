#!/usr/bin/env bash

#
# SSL/TLS Connection Diagnostic Tool
# Usage: ./ssl-diag.sh <hostname> [port]
#
# Establishes an SSL connection to a given FQDN and displays detailed
# information useful for diagnosing TCP and TLS negotiation issues.
#

set -o pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Default values
DEFAULT_PORT=443
TIMEOUT=10

# Parse arguments
if [ $# -lt 1 ]; then
    echo "Usage: $0 <hostname> [port]"
    echo "Example: $0 example.com 443"
    exit 1
fi

HOSTNAME="$1"
PORT="${2:-$DEFAULT_PORT}"

# Function to print section headers
print_header() {
    echo -e "\n${CYAN}========================================${NC}"
    echo -e "${CYAN}$1${NC}"
    echo -e "${CYAN}========================================${NC}"
}

# Function to print success message
print_success() {
    echo -e "${GREEN}✓${NC} $1"
}

# Function to print error message
print_error() {
    echo -e "${RED}✗${NC} $1"
}

# Function to print warning message
print_warning() {
    echo -e "${YELLOW}⚠${NC} $1"
}

# Function to print info message
print_info() {
    echo -e "${BLUE}ℹ${NC} $1"
}

# Start diagnostics
echo -e "${CYAN}╔════════════════════════════════════════╗${NC}"
echo -e "${CYAN}║   SSL/TLS Connection Diagnostics       ║${NC}"
echo -e "${CYAN}╔════════════════════════════════════════╗${NC}"
echo -e "Target: ${YELLOW}${HOSTNAME}:${PORT}${NC}"
echo -e "Timestamp: $(date '+%Y-%m-%d %H:%M:%S %Z')"

# 1. DNS Resolution
print_header "1. DNS RESOLUTION"
if IP_ADDRESSES=$(dig +short "$HOSTNAME" A 2>&1); then
    if [ -n "$IP_ADDRESSES" ]; then
        print_success "DNS resolution successful"
        echo "$IP_ADDRESSES" | while read -r ip; do
            echo "  → $ip"
        done
        PRIMARY_IP=$(echo "$IP_ADDRESSES" | head -n1)
    else
        print_error "No A records found for $HOSTNAME"
        exit 1
    fi
else
    print_error "DNS resolution failed"
    echo "$IP_ADDRESSES"
    exit 1
fi

# Check for IPv6
if IPV6_ADDRESSES=$(dig +short "$HOSTNAME" AAAA 2>&1); then
    if [ -n "$IPV6_ADDRESSES" ]; then
        print_info "IPv6 addresses found:"
        echo "$IPV6_ADDRESSES" | while read -r ip; do
            echo "  → $ip"
        done
    fi
fi

# 2. TCP Connection Test
print_header "2. TCP CONNECTIVITY"
print_info "Testing TCP connection to ${HOSTNAME}:${PORT}..."

if timeout "$TIMEOUT" bash -c "cat < /dev/null > /dev/tcp/${HOSTNAME}/${PORT}" 2>/dev/null; then
    print_success "TCP connection successful"
    
    # Measure connection time
    START_TIME=$(date +%s%N)
    timeout "$TIMEOUT" bash -c "cat < /dev/null > /dev/tcp/${HOSTNAME}/${PORT}" 2>/dev/null
    END_TIME=$(date +%s%N)
    DURATION=$(( (END_TIME - START_TIME) / 1000000 ))
    print_info "Connection time: ${DURATION}ms"
else
    print_error "TCP connection failed - port may be closed or filtered"
    exit 1
fi

# 3. Basic Network Path
print_header "3. NETWORK PATH (TRACEROUTE)"
print_info "Tracing route to ${HOSTNAME}..."
if command -v traceroute &> /dev/null; then
    traceroute -m 10 -w 2 "$HOSTNAME" 2>&1 | head -n 12
else
    print_warning "traceroute not available"
fi

# 4. SSL/TLS Handshake
print_header "4. SSL/TLS HANDSHAKE"

# Test connection with OpenSSL
print_info "Attempting SSL/TLS connection..."
OPENSSL_OUTPUT=$(echo "Q" | timeout "$TIMEOUT" openssl s_client -connect "${HOSTNAME}:${PORT}" -servername "${HOSTNAME}" 2>&1)
OPENSSL_EXIT=$?

if [ $OPENSSL_EXIT -eq 0 ] || echo "$OPENSSL_OUTPUT" | grep -q "Verify return code: 0"; then
    print_success "SSL/TLS handshake successful"
else
    print_error "SSL/TLS handshake failed or had warnings"
fi

# Extract protocol version
if PROTOCOL=$(echo "$OPENSSL_OUTPUT" | grep "Protocol" | head -n1 | awk '{print $3}'); then
    if [ -n "$PROTOCOL" ]; then
        print_info "Protocol: $PROTOCOL"
        
        # Warn about old protocols
        if [[ "$PROTOCOL" =~ TLSv1[.][0-1] ]] || [[ "$PROTOCOL" =~ SSLv ]]; then
            print_warning "Insecure protocol version detected: $PROTOCOL"
        fi
    fi
fi

# Extract cipher suite
if CIPHER=$(echo "$OPENSSL_OUTPUT" | grep "Cipher" | head -n1 | awk '{print $3}'); then
    if [ -n "$CIPHER" ]; then
        print_info "Cipher: $CIPHER"
        
        # Warn about weak ciphers
        if [[ "$CIPHER" =~ (RC4|DES|MD5|NULL|EXPORT|anon) ]]; then
            print_warning "Weak or insecure cipher detected: $CIPHER"
        fi
    fi
fi

# 5. Certificate Information
print_header "5. CERTIFICATE DETAILS"

# Get certificate
CERT_OUTPUT=$(echo "Q" | openssl s_client -connect "${HOSTNAME}:${PORT}" -servername "${HOSTNAME}" 2>/dev/null | openssl x509 -noout -text 2>/dev/null)

if [ -n "$CERT_OUTPUT" ]; then
    # Subject
    SUBJECT=$(echo "Q" | openssl s_client -connect "${HOSTNAME}:${PORT}" -servername "${HOSTNAME}" 2>/dev/null | openssl x509 -noout -subject 2>/dev/null | sed 's/subject=//')
    if [ -n "$SUBJECT" ]; then
        print_info "Subject: $SUBJECT"
    fi
    
    # Issuer
    ISSUER=$(echo "Q" | openssl s_client -connect "${HOSTNAME}:${PORT}" -servername "${HOSTNAME}" 2>/dev/null | openssl x509 -noout -issuer 2>/dev/null | sed 's/issuer=//')
    if [ -n "$ISSUER" ]; then
        print_info "Issuer: $ISSUER"
    fi
    
    # Validity dates
    NOT_BEFORE=$(echo "Q" | openssl s_client -connect "${HOSTNAME}:${PORT}" -servername "${HOSTNAME}" 2>/dev/null | openssl x509 -noout -startdate 2>/dev/null | cut -d= -f2)
    NOT_AFTER=$(echo "Q" | openssl s_client -connect "${HOSTNAME}:${PORT}" -servername "${HOSTNAME}" 2>/dev/null | openssl x509 -noout -enddate 2>/dev/null | cut -d= -f2)
    
    if [ -n "$NOT_BEFORE" ]; then
        print_info "Valid from: $NOT_BEFORE"
    fi
    
    if [ -n "$NOT_AFTER" ]; then
        print_info "Valid until: $NOT_AFTER"
        
        # Check if certificate is expired or expiring soon
        EXPIRY_EPOCH=$(date -j -f "%b %d %T %Y %Z" "$NOT_AFTER" "+%s" 2>/dev/null || date -d "$NOT_AFTER" "+%s" 2>/dev/null)
        CURRENT_EPOCH=$(date "+%s")
        
        if [ -n "$EXPIRY_EPOCH" ]; then
            DAYS_UNTIL_EXPIRY=$(( (EXPIRY_EPOCH - CURRENT_EPOCH) / 86400 ))
            
            if [ $DAYS_UNTIL_EXPIRY -lt 0 ]; then
                print_error "Certificate has EXPIRED!"
            elif [ $DAYS_UNTIL_EXPIRY -lt 30 ]; then
                print_warning "Certificate expires in $DAYS_UNTIL_EXPIRY days"
            else
                print_success "Certificate valid for $DAYS_UNTIL_EXPIRY days"
            fi
        fi
    fi
    
    # Subject Alternative Names (SANs)
    SANS=$(echo "$CERT_OUTPUT" | grep -A1 "Subject Alternative Name" | tail -n1 | sed 's/DNS://g' | sed 's/,//g')
    if [ -n "$SANS" ]; then
        print_info "Subject Alternative Names:"
        echo "$SANS" | tr ',' '\n' | while read -r san; do
            echo "  → $(echo $san | xargs)"
        done
    fi
    
    # Check if hostname matches certificate
    print_info "Hostname validation:"
    VERIFY_RESULT=$(echo "$OPENSSL_OUTPUT" | grep "Verify return code:" | cut -d: -f2- | xargs)
    
    if echo "$VERIFY_RESULT" | grep -q "0 (ok)"; then
        print_success "Certificate is valid for $HOSTNAME"
    else
        print_error "Certificate validation issue: $VERIFY_RESULT"
    fi
else
    print_error "Could not retrieve certificate information"
fi

# 6. Supported TLS Versions
print_header "6. SUPPORTED TLS VERSIONS"

for version in ssl3 tls1 tls1_1 tls1_2 tls1_3; do
    VERSION_NAME=$(echo "$version" | tr '_' '.' | tr '[:lower:]' '[:upper:]')
    
    if timeout 5 openssl s_client -connect "${HOSTNAME}:${PORT}" -servername "${HOSTNAME}" -"${version}" </dev/null >/dev/null 2>&1; then
        if [[ "$version" =~ (ssl3|tls1|tls1_1) ]]; then
            print_warning "$VERSION_NAME: Supported (insecure)"
        else
            print_success "$VERSION_NAME: Supported"
        fi
    else
        print_info "$VERSION_NAME: Not supported"
    fi
done

# 7. Certificate Chain
print_header "7. CERTIFICATE CHAIN"
print_info "Certificate chain validation:"

CHAIN_OUTPUT=$(echo "Q" | openssl s_client -connect "${HOSTNAME}:${PORT}" -servername "${HOSTNAME}" -showcerts 2>/dev/null)

if [ -n "$CHAIN_OUTPUT" ]; then
    CERT_COUNT=$(echo "$CHAIN_OUTPUT" | grep -c "BEGIN CERTIFICATE")
    print_info "Chain depth: $CERT_COUNT certificate(s)"
    
    # Show chain
    echo "$OPENSSL_OUTPUT" | awk '/Certificate chain/,/---/' | grep -E '^\s*[0-9]' | while read -r line; do
        echo "  $line"
    done
else
    print_warning "Could not retrieve certificate chain"
fi

# 8. OCSP Stapling
print_header "8. OCSP STAPLING"
OCSP_OUTPUT=$(echo "Q" | openssl s_client -connect "${HOSTNAME}:${PORT}" -servername "${HOSTNAME}" -status 2>&1)

if echo "$OCSP_OUTPUT" | grep -q "OCSP Response Status: successful"; then
    print_success "OCSP stapling is enabled"
else
    print_info "OCSP stapling is not enabled or not available"
fi

# 9. Common Issues Check
print_header "9. COMMON ISSUES CHECK"

# Check for SNI support
SNI_OUTPUT=$(echo "Q" | openssl s_client -connect "${HOSTNAME}:${PORT}" -servername "${HOSTNAME}" 2>&1)
NO_SNI_OUTPUT=$(echo "Q" | openssl s_client -connect "${HOSTNAME}:${PORT}" 2>&1)

if [ "$SNI_OUTPUT" != "$NO_SNI_OUTPUT" ]; then
    print_info "SNI (Server Name Indication) is required for this host"
fi

# Check for redirects (HTTP to HTTPS)
if [ "$PORT" = "443" ]; then
    print_info "Checking if HTTP port 80 redirects to HTTPS..."
    if timeout 5 bash -c "cat < /dev/null > /dev/tcp/${HOSTNAME}/80" 2>/dev/null; then
        HTTP_RESPONSE=$(timeout 5 curl -s -I -L "http://${HOSTNAME}" 2>/dev/null | head -n1)
        if [ -n "$HTTP_RESPONSE" ]; then
            print_success "HTTP port 80 is accessible: $HTTP_RESPONSE"
        fi
    else
        print_info "HTTP port 80 is not accessible"
    fi
fi

# 10. Summary
print_header "10. SUMMARY"

ERRORS=$(echo "$OPENSSL_OUTPUT" | grep -i "error" | grep -v "verify error:num=0" || true)
if [ -n "$ERRORS" ]; then
    print_error "Errors detected during connection:"
    echo "$ERRORS" | while read -r line; do
        echo "  → $line"
    done
else
    print_success "No errors detected"
fi

echo -e "\n${GREEN}Diagnostic complete!${NC}\n"

# Return appropriate exit code
if echo "$VERIFY_RESULT" | grep -q "0 (ok)"; then
    exit 0
else
    exit 1
fi
