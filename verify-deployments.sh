#!/usr/bin/env bash
# Checks that the mainnet deployments run the code compiled from this repository.
# The addresses are the same on Ethereum, Polygon and zkSync Era: run it once per chain.
#
# Usage: ./verify-deployments.sh <rpc-url>
# Needs forge, cast and jq.
set -euo pipefail

RPC_URL=${1:?usage: $0 <rpc-url>}

SYG_TOKEN=0x7030fe438be6ed196b8886616bbf5a245c267339
SYG_TOKEN_DESTROYED=0x0e4bbe4ac7e8cfd32c2b36deab9637d08b765a60
SYG_FACTORY=0x11b2af61c6433e898f8a24138fc58318ce543aff
SYG_FACTORY_PROXY=0x7427f3e0e32eb1ee19516aa5c6abc99267a3ec89

cd "$(dirname "$0")"
forge build --quiet SygToken/contracts/SygToken.sol SygTokenDestroyed/contracts/SygTokenDestroyed.sol \
  SygFactory/contracts/SygFactory.sol libs/UUPSProxy/contracts/UUPSProxy.sol

FAILED=0

# The CBOR metadata hash covers each source file's exact text and path. The paths differ from the
# build that was deployed (apps/tokenization/... in the monorepo), so zero the hash, here and in
# nested creation code (SygFactory embeds UUPSProxy's). It is never executed.
strip_metadata() {
  sed -E 's/a2646970667358221220[0-9a-f]{64}/a2646970667358221220'"$(printf '0%.0s' {1..64})"'/g'
}

check() {
  local expected=$1 actual=$2 label=$3
  if [ "$expected" = "$actual" ]; then
    echo "OK        $label"
  else
    echo "MISMATCH  $label"
    FAILED=1
  fi
}

for entry in SygToken:$SYG_TOKEN SygTokenDestroyed:$SYG_TOKEN_DESTROYED SygFactory:$SYG_FACTORY UUPSProxy:$SYG_FACTORY_PROXY; do
  name=${entry%%:*}
  address=${entry#*:}
  artifact=out/$name.sol/$name.json
  local_code=$(jq -r .deployedBytecode.object "$artifact")

  # Every immutable here is the UUPS `__self = address(this)`, so it is filled with the
  # contract's own address. A new immutable with another value shows up as a mismatch.
  for start in $(jq -r '.deployedBytecode.immutableReferences // {} | .[][] | .start' "$artifact"); do
    i=$((2 + 2 * start))
    local_code=${local_code:0:i}$(printf '%024d' 0)${address#0x}${local_code:i+64}
  done

  check "$(strip_metadata <<<"$local_code")" "$(cast code "$address" --rpc-url "$RPC_URL" | strip_metadata)" \
    "$name bytecode at $address"
done

check $SYG_FACTORY "$(cast implementation $SYG_FACTORY_PROXY --rpc-url "$RPC_URL" | tr 'A-F' 'a-f')" \
  "SygFactory proxy implementation"
check $SYG_TOKEN "$(cast call $SYG_FACTORY_PROXY 'getSygTokenImplementation()(address)' --rpc-url "$RPC_URL" | tr 'A-F' 'a-f')" \
  "SygFactory SygToken implementation"
check $SYG_TOKEN_DESTROYED "$(cast call $SYG_FACTORY_PROXY 'getSygTokenDestroyedImplementation()(address)' --rpc-url "$RPC_URL" | tr 'A-F' 'a-f')" \
  "SygFactory SygTokenDestroyed implementation"

exit $FAILED
