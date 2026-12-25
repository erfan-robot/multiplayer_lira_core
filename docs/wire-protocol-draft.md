# Proposed v1 cross-engine packet envelope (MIM-16)

**Status: draft for owner review, not an implemented or approved protocol.**
Baseline: [MIM-15 payload inventory](payload-inventory.md) at PoC07
`28ad5b068eff7bfeb1e135bd7c367bf2d31ae708`. This draft addresses
MIMICO-066/069 and just the common envelope plus a deliberately small
reference movement/static-arena payload. It does not redefine either
engine's native physics or the existing Godot game protocol.

## Proposed contract

One transport message is one packet. The fixed 32-byte header is followed
by exactly `payload_length` bytes. All multibyte values use little-endian
byte order; integers are explicitly unsigned unless signed below. Float32 is
IEEE 754 binary32 little-endian. No alignment/padding, trailing bytes, native
object serialization, compression or implicit version conversion. The
proposed packet limit is 1024 bytes including header (payload ≤ 992).
Reliable stream framing, if later needed, is a transport adapter responsibility.

| Byte offset | Width | Field | v1 meaning |
| --- | ---: | --- | --- |
| 0 | 4 | magic | ASCII `MIMI` (4d 49 4d 49) |
| 4 | 1 | major | 1 |
| 5 | 1 | minor | 0; any other version rejected until explicitly supported |
| 6 | 1 | packet kind | 1 = input batch; 2 = authoritative checkpoint snapshot |
| 7 | 1 | flags | 0; all bits reserved |
| 8 | 2 | payload length | exact bytes after header, 1..992, schema-specific check |
| 10 | 2 | payload schema | 1 = reference input; 2 = reference checkpoint; schema/kind must match |
| 12 | 4 | entity ID | 1..0x7fffffff, assigned by authority to one entity |
| 16 | 4 | epoch | 1..0x7fffffff, authority session/world epoch |
| 20 | 4 | generation | 1..0x7fffffff, entity incarnation/ownership generation |
| 24 | 4 | authority tick | 0..0x7fffffff on snapshots; 0xffffffff sentinel on inputs |
| 28 | 4 | authoritative ACK | 0..0x7fffffff on snapshots; 0xffffffff sentinel on inputs |

Epoch and generation are independent authority-issued values, not client
chosen. Transport session identity and authenticated sender association are
out of band; the header is **not** authentication or tamper resistance.
No sentinel, zero ID or value above 0x7fffffff is an admitted Lira ID/tick/
sequence. Tick/sequence wrap is unsupported in current core: propose
controlled epoch/checkpoint rollover before exhaustion, never signed
overflow or modulo ordering. Starting queue ACK 0 is existing behavior;
the first ordinary input should have sequence 1. No input/header ACK can be
used to advance the server's frontier. A snapshot ACK represents the actual
authoritative consumed frontier, not packets received.

## Schema 1 — reference input batch (kind 1)

Payload is count u8 (1..10) then count strictly ascending, unique records
of exactly 9 bytes: sequence u32 (0..0x7fffffff; admission still requires
> current ACK), x s16, z s16, flags u8. Bit 0 sprint, all others zero.
Packet length is 32 + 1 + 9 * count. Direction components are proposed
normalized before encoding as for Babylon's `input()`; no NaN/infinity.
Quantize each component after taking the normalized vector by rounding
nearest with ties away from zero, times 32767; reject encoded -32768.
Integer squared norm must be ≤ 32768² to allow quantization roundoff;
decode by division by 32767, then normalize slight overshoot to length 1.
No partial batch commit on structural/schema errors. Out-of-order *packets*
and retransmitted commands are allowed by the transport; the native
admission layer passes structurally valid sequences to the existing Lira
queue (duplicates, too-old and >120 ahead are rejected there). A packet
must not bypass the existing per-peer rate/backlog rules.

This reference input maps directly to Babylon's `PlayerInput` in
[contracts.ts](../games/babylon/src/contracts.ts). A small matching Godot
reference adapter would map move X/Z and sprint explicitly, not infer the
nine-field Kristallrennen `ControllerInput`. The current Godot 29-byte
codec (direction/look/digital axes, forces, mask, menu flag) is not schema
1. A distinct negotiated game-input schema must be specified later, or a
different adapter deliberately selected by both endpoints; do not silently
drop fields.

## Schema 2 — reference authoritative checkpoint (kind 2)

Exactly 24 payload bytes: position x/y/z then velocity x/y/z, six binary32
values. Meters and meters/second in a negotiated coordinate basis. Proposed
reference bounds per component: absolute position ≤ 10,000 m, velocity
≤ 256 m/s, all finite; reject nonfinite/overflow, including NaN and infinity.
Sender canonicalizes -0 to +0; decoder accepts either and canonicalizes to
+0. Reject unexpected bytes/lengths. Snapshot header includes tick, ACK,
entity, epoch and generation. A snapshot is queued and checked at a fixed
native simulation boundary; never advance ACK merely because it decoded.
The adapter validates checkpoint compatibility, native restore atomically,
then commit via existing `ReplayCoordinator`. Invalid or stale snapshots
must leave replay frontier, history and world unchanged. A lost history
range triggers explicit resync, never guessed state. This BodyState is
**only** the static-arena reference model, not a fully restorable dynamic
world, not a presentation interpolation packet, and not a universal
native character checkpoint.

The current Godot reference locomotion checkpoint is 45 bytes with yaw,
step counter, pressed mask, dash/cooldown and grounded/block flags
(`mimico.base.v1`); the game's world keyframes/deltas carry game-specific
projection fields, baseline ticks and entity sets. Reserve distinct
future schema identifiers (e.g. 0x0101 Godot game input, 0x0102 Godot
prediction checkpoint, 0x0103 world presentation) but reject them in v1
until each is precisely specified, reviewed and negotiated. Do not copy
native bytes blindly or use the Babylon two-vector checkpoint to restore
the different Godot locomotion model. The same envelope can be extended
with game-specific contracts without moving collision, simulation, native
transport, state storage or numeric policy into generated Lira.

## Admission and recovery

1. Receive into bounded byte buffer; reject <32 or >1024 bytes before
   parsing. Check magic, exact version, kind/flags and exact length; unknown
   kind/schema is rejected, never fallback to a different decoder.
2. Check connected peer/session, source authority for snapshots, assigned
   entity and epoch/generation before expensive decode or mutation. Reject
   wrong generation/epoch; new assignment/checkpoint must follow explicit
   negotiated authority state, never be triggered by an isolated datagram.
3. Decode into temporary immutable native data; validate all field domains,
   count/length and schema; reject entire malformed packet before calling
   Lira. Then apply existing per-record queue admission and snapshot
   monotonicity at fixed boundary. Do not conflate delivered packet,
   admitted input, simulated input or replay ACK.
4. Proposal: unreliable ordered input and checkpoints with bounded repeated
   recent input history; reliable control for session assignment, capability/
   schema negotiation and explicit resync request/response. Kind 3/4
   (resync request/response), presentation baseline/delta messages and
   handshake details are deliberately **not implemented or assigned**
   here. Until specified, reject them; design them as separate dependent
   tasks. No automatic real transport implementation from this draft.
5. Native adapter handles source identity, rate limiting, coordinate basis,
   physics ownership and checkpoint validity. No claim of secure transport
   or deterministic cross-engine physics. Validate byte-compatibility
   separately from motion/replay conformance.

## Golden packet cases (draft fixtures, not a codec)

[wire-protocol-goldens.json](wire-protocol-goldens.json) is a static byte
fixture catalog. The two valid reference examples are explicit little-endian
hex, including complete header and payload:

- Input: entity 42, epoch 3, generation 5, input sequences 7/8, directions
  (+1,0) and (0,-1), sprint true/false. 51 packet bytes, 19 payload bytes.
- Snapshot: same identity, tick 120, ACK 8, position [1,-2,0.5],
  velocity [0,0,3]. 56 packet bytes, 24 payload bytes.

Malformed cases derive from these fixtures with exact offset substitutions
or truncation. Semantic rejection cases depend on the receiver context:
wrong authenticated sender, epoch/generation mismatch, stale snapshot,
out-of-order/duplicate input sequences within a batch, and replay ACK
regression. Structural decoding must not mutate on failure. Valid bytes
are not necessarily admissible commands (e.g. sequence 7 already ACKed).
These are candidate golden vectors for later TypeScript and Godot native
codec tests. They are **not** proof an encoder/decoder exists or that the
engines produce the same physics response.

## Alternatives and owner review before implementation

| Choice | Alternative | Proposed default / question for owner |
| --- | --- | --- |
| Header | separate header per kind; variable-length tagged fields | fixed common 32 bytes, explicit schema ID; simpler first validation, modest overhead. Confirm. |
| Payload design | one universal game state | reference minimal plus negotiated separate game schemas; preserves richer native Godot state. Confirm whether first demo uses strict shared minimal locomotion or game-specific payloads. |
| Numeric representation | all float32 inputs; JSON transport | s16 normalized axes for exact golden bytes, float32 reference snapshots. Confirm range/units/basis and bounds; choose wider ranges or position quantization only with measured need. |
| Session and wrap | modulo sequence arithmetic; implicit new epoch | authority-managed explicit epoch/generation and controlled rollover; no wrap semantics in current Lira. Confirm reconnect policy and negotiated ID namespace. |
| Transport | reliable-only versus unreliable data/reliable control | unreliable bounded data plus reliable control recommended, but choose actual ENet/WebSocket/WebRTC or other adapter after owner review of practical browser/server constraints. This draft does not choose or add a dependency. |
| Recovery | full checkpoint per resync versus delta/keyframe protocol | reference full checkpoint first; specify resync and game/presentation baselines separately. Confirm checkpoint ownership and model compatibility. |

**Review gate:** MIM-16 can be completed as a documented proposal with
internally checked byte fixtures. MIM-9 and MIM-8 remain open. No codec,
new network stack, generated behavior, schema promotion, or claims of
cross-engine golden conformance until the owner reviews these choices
and separately scopes implementation tasks.

## Draft verification

Deno 2 `deno eval` independently read the JSON hex with DataView:
checked both full headers, packet/payload sizes and all expected values
(little-endian integer/float offsets), checked that each of 31 unique
structural mutation definitions fits or deliberately changes its base
bytes, and counted six contextual rejection cases. The oversized fixture
exceeds 1024 bytes. This confirms fixture consistency, not a production
parser's rejection behavior. No runtime codec, native engine or transport
test was run for this documentation-only proposal. The existing Deno
registry blocker in MIM-12 remains separate.
