# xGRIB 0.6.1 preview integration

The base is pob220/xgrib_pi at `180647569dbd006fceaed19fb79cb39d0f2c8bc7`
with Generator 0.4.1 at `76843f89c562af2c82ab962d10059bcb218b140f`.
Apply `xgrib-provider-061.patch` from the repository root of xGRIB before
building. The patch carries the environment provider, file digest tests,
wire contract and wind horizon from preview `e9e392b4724101fb8358420977211fbdb4219a8c`.
It preserves the new late-initialization conflict check and forecast grid
details. Activation reports a failure if xGRIB cannot open the generated file.

Each target runs the upstream Linux package checks and a separate acceptance
test in the isolated preview. The bundled GRIB plugin must remain disabled
when xGRIB is active. The preview uses the original API 1.21 core.
