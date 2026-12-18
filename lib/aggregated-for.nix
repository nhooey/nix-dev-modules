# Pulls one flake-output field (e.g. "packages" or "legacyPackages") from every
# non-infrastructure input in `inputs` for `system`, defaulting to `{ }` when an
# input does not expose the field or does not support `system`, and merges them
# in sorted input-name order.
#
# `metaKeys` (default `[ "default" ]`) are stripped before merging so one input's
# `default` alias does not silently shadow another's. Single-package flakes that
# expose only `default` (no remaining named attributes after stripping `metaKeys`)
# have their `default` promoted to `<input-name>`. Last input still wins on
# real-name collisions.
{ lib }:
{
  inputs,
  infrastructureInputs ? [ ],
  metaKeys ? [ "default" ],
}:
let
  aggregatedInputs = builtins.removeAttrs inputs infrastructureInputs;
in
field: system:
lib.foldl' (
  acc: name:
  let
    attrs = aggregatedInputs.${name}.${field}.${system} or { };
    named = builtins.removeAttrs attrs metaKeys;
    promoted = if attrs ? default && named == { } then { ${name} = attrs.default; } else { };
  in
  acc // promoted // named
) { } (builtins.attrNames aggregatedInputs)
