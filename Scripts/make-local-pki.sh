#!/bin/sh
# Generates the private PKI for SideDeck's built-in installer.
#
#   CA   : EC P-256, name-constrained to sidedeck.backloop.dev, so it can only
#          ever vouch for that one host (which resolves to 127.0.0.1). The CA
#          key stays in .pki/ and is NEVER committed or bundled.
#   Leaf : EC P-256, SAN sidedeck.backloop.dev, serverAuth, CA:FALSE, 800 days.
#          Apple rejects TLS server certificates valid for more than 825 days.
#
# Output (Resources/LocalInstall/, bundled into the app):
#   SideDeckLocalTLS.p12        leaf certificate + key (password: sidedeck)
#   SideDeckLocalCA.cer         public CA certificate (DER)
#   SideDeckLocalCA.mobileconfig  profile that installs the CA on the phone
#
# Re-running with an existing .pki/ is a renewal: a new leaf under the same CA,
# so the phone keeps trusting it and nobody has to install the profile again.
#
# Usage: sh Scripts/make-local-pki.sh [--leaf-days N]
set -eu

# Git Bash on Windows rewrites arguments that start with "/" into paths, which
# breaks openssl's -subj. Ignored by macOS and Linux shells.
MSYS2_ARG_CONV_EXCL='*'
export MSYS2_ARG_CONV_EXCL

HOST="sidedeck.backloop.dev"
OUT="Resources/LocalInstall"
PKI_DIR=".pki"
LEAF_DAYS=800
MAX_LEAF_DAYS=825
P12_PASSWORD="sidedeck"
CA_DAYS=1825

while [ $# -gt 0 ]; do
  case "$1" in
    --leaf-days) LEAF_DAYS="$2"; shift 2 ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done

[ "$LEAF_DAYS" -le "$MAX_LEAF_DAYS" ] 2>/dev/null \
  || { echo "ERROR: --leaf-days must be an integer <= $MAX_LEAF_DAYS" >&2; exit 2; }

# Kept beside the CA rather than in /tmp: a native openssl on Windows cannot
# open an MSYS-style /tmp path.
TMP="$PKI_DIR/tmp.$$"
mkdir -p "$TMP"
trap 'rm -rf "$TMP"' EXIT
umask 077

mkdir -p "$PKI_DIR" "$OUT"
CA_KEY="$PKI_DIR/ca.key"
CA_CRT="$PKI_DIR/ca.crt"

if [ ! -f "$CA_KEY" ] || [ ! -f "$CA_CRT" ]; then
  echo "==> Creating private CA, name-constrained to $HOST"
  openssl ecparam -name prime256v1 -genkey -noout | openssl pkcs8 -topk8 -nocrypt -out "$CA_KEY"
  cat > "$TMP/ca.ext" <<EOF
basicConstraints=critical,CA:TRUE,pathlen:0
keyUsage=critical,keyCertSign,cRLSign
subjectKeyIdentifier=hash
nameConstraints=critical,permitted;DNS:$HOST
EOF
  openssl req -new -key "$CA_KEY" -subj "/O=SideDeck Local/CN=SideDeck Local Installer CA" -out "$TMP/ca.csr"
  openssl x509 -req -in "$TMP/ca.csr" -signkey "$CA_KEY" -days "$CA_DAYS" -sha256 \
    -extfile "$TMP/ca.ext" -out "$CA_CRT" 2>/dev/null
  chmod 600 "$CA_KEY"
else
  echo "==> Reusing existing CA $CA_CRT (renewal keeps the phone's trust)"
  openssl x509 -in "$CA_CRT" -noout -checkend $((86400 * 30)) >/dev/null \
    || { echo "ERROR: CA expires within 30 days; delete $PKI_DIR to start a new one (re-trust required)" >&2; exit 1; }
fi

echo "==> Issuing leaf for $HOST ($LEAF_DAYS days)"
openssl ecparam -name prime256v1 -genkey -noout | openssl pkcs8 -topk8 -nocrypt -out "$TMP/server.pem"
openssl req -new -key "$TMP/server.pem" -subj "/O=SideDeck Local/CN=$HOST" -out "$TMP/server.csr"
cat > "$TMP/leaf.ext" <<EOF
subjectAltName=DNS:$HOST
basicConstraints=critical,CA:FALSE
keyUsage=critical,digitalSignature
extendedKeyUsage=serverAuth
authorityKeyIdentifier=keyid
subjectKeyIdentifier=hash
EOF
openssl x509 -req -in "$TMP/server.csr" -CA "$CA_CRT" -CAkey "$CA_KEY" \
  -CAcreateserial -CAserial "$TMP/ca.srl" -days "$LEAF_DAYS" -sha256 \
  -extfile "$TMP/leaf.ext" -out "$TMP/server.crt" 2>/dev/null

echo "==> Verifying"
openssl verify -CAfile "$CA_CRT" -purpose sslserver -verify_hostname "$HOST" "$TMP/server.crt" >/dev/null \
  || { echo "ERROR: leaf does not verify against the CA for $HOST" >&2; exit 1; }
openssl x509 -in "$TMP/server.crt" -noout -text > "$TMP/leaf.txt"
grep -q "CA:FALSE" "$TMP/leaf.txt" \
  && grep -q "TLS Web Server Authentication" "$TMP/leaf.txt" \
  && grep -q "DNS:$HOST" "$TMP/leaf.txt" \
  || { echo "ERROR: leaf extensions are wrong" >&2; exit 1; }
[ "$(openssl x509 -in "$TMP/server.crt" -noout -pubkey | openssl sha256)" = \
  "$(openssl pkey -in "$TMP/server.pem" -pubout | openssl sha256)" ] \
  || { echo "ERROR: leaf key does not match leaf certificate" >&2; exit 1; }
openssl x509 -in "$CA_CRT" -noout -checkend $((86400 * LEAF_DAYS)) >/dev/null \
  || { echo "ERROR: CA expires before the leaf would" >&2; exit 1; }

echo "==> Writing $OUT"
# PBE-SHA1-3DES rather than OpenSSL 3's default AES/PBES2: Security.framework
# reads both, but 3DES also works on the oldest iOS this app supports.
openssl pkcs12 -export -inkey "$TMP/server.pem" -in "$TMP/server.crt" -certfile "$CA_CRT" \
  -name "SideDeck Local Installer" -passout "pass:$P12_PASSWORD" \
  -keypbe PBE-SHA1-3DES -certpbe PBE-SHA1-3DES -macalg sha1 \
  -out "$OUT/SideDeckLocalTLS.p12"
openssl pkcs12 -in "$OUT/SideDeckLocalTLS.p12" -passin "pass:$P12_PASSWORD" -nokeys 2>/dev/null \
  | grep -q "BEGIN CERTIFICATE" \
  || { echo "ERROR: the exported .p12 cannot be reopened" >&2; exit 1; }
openssl x509 -in "$CA_CRT" -outform DER -out "$OUT/SideDeckLocalCA.cer"

uuid() {
  hex="$(openssl rand -hex 16)"
  printf '%s-%s-%s-%s-%s\n' \
    "$(printf '%s' "$hex" | cut -c1-8)" \
    "$(printf '%s' "$hex" | cut -c9-12)" \
    "$(printf '%s' "$hex" | cut -c13-16)" \
    "$(printf '%s' "$hex" | cut -c17-20)" \
    "$(printf '%s' "$hex" | cut -c21-32)"
}

CA_B64="$(openssl base64 -A -in "$OUT/SideDeckLocalCA.cer")"
CA_FP="$(openssl x509 -in "$CA_CRT" -noout -fingerprint -sha256 | cut -d= -f2)"

cat > "$OUT/SideDeckLocalCA.mobileconfig" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>PayloadContent</key>
	<array>
		<dict>
			<key>PayloadCertificateFileName</key>
			<string>SideDeckLocalCA.cer</string>
			<key>PayloadContent</key>
			<data>$CA_B64</data>
			<key>PayloadDescription</key>
			<string>Lets SideDeck serve installs to this iPhone from a local HTTPS address. It cannot sign apps and is not related to your Apple certificate.</string>
			<key>PayloadDisplayName</key>
			<string>SideDeck Local Installer CA</string>
			<key>PayloadIdentifier</key>
			<string>com.sidedeck.localinstaller.ca</string>
			<key>PayloadType</key>
			<string>com.apple.security.root</string>
			<key>PayloadUUID</key>
			<string>$(uuid)</string>
			<key>PayloadVersion</key>
			<integer>1</integer>
		</dict>
	</array>
	<key>PayloadDescription</key>
	<string>Required once for SideDeck to install apps on this device without another app.</string>
	<key>PayloadDisplayName</key>
	<string>SideDeck Local Installer</string>
	<key>PayloadIdentifier</key>
	<string>com.sidedeck.localinstaller</string>
	<key>PayloadOrganization</key>
	<string>SideDeck</string>
	<key>PayloadRemovalDisallowed</key>
	<false/>
	<key>PayloadType</key>
	<string>Configuration</string>
	<key>PayloadUUID</key>
	<string>$(uuid)</string>
	<key>PayloadVersion</key>
	<integer>1</integer>
</dict>
</plist>
EOF

chmod 644 "$OUT/SideDeckLocalTLS.p12" "$OUT/SideDeckLocalCA.cer" "$OUT/SideDeckLocalCA.mobileconfig"

echo "==> Done"
echo "    hostname    : $HOST"
echo "    CA sha256   : $CA_FP"
echo "    leaf expiry : $(openssl x509 -in "$TMP/server.crt" -noout -enddate | cut -d= -f2)"
echo "    p12 password: $P12_PASSWORD"
