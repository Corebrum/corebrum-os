# 0143. Port 8765 is reserved for Getting Started

Date: 2026-12-01
Status: Accepted

## Context

`corebrum-getting-started.service` serves `/usr/share/corebrum/getting-started/` on `127.0.0.1:8765`. Firefox policy and Super+Space Getting Started use that URL. Corebrum Synapse Eyes previously defaulted to the same port, so whichever process bound first could break the other with 404 responses.

## Decision

- Corebrum keeps Getting Started on **8765**. No other Corebrum-owned loopback service should use that port.
- Synapse Eyes defaults to **8767** (`docs/decisions/0011-eyes-loopback-port.md` in corebrum-synapse). Synapse desktop signaling stays on **8766**.

## Consequences

Desktop validation still expects `corebrum-getting-started.service` on 8765. Robots with old Synapse builds that default Eyes to 8765 should upgrade Synapse or run Eyes with `--port 8767`. Getting Started and Eyes can coexist after both sides ship this split. Foxglove also defaults to 8765. Getting Started keeps that port. Point Foxglove at another port on a machine that runs both. The server reads `COREBRUM_GETTING_STARTED_PORT`, and the homepage, Super+Space row, and validation still use 8765 unless those are changed with it.