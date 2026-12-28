Conformance tests
=================

This runs Google's [conformance tests](https://github.com/protocolbuffers/protobuf/tree/main/conformance). The test runner starts `testee.raku` and sends it messages. `testee.raku` decodes them, encodes them again, and sends them back to be checked.

Only the proto3 binary format is tested. Tests for JSON, the text format and proto2 are skipped.

Setup
-----

These need `npm`, `curl` and `unzip`, on Linux or macOS. Run them in this directory; everything goes into `build`.

Get the test runner and its protos:

```sh
npm install --prefix build protobuf-conformance@37.0.0
```

Get the protos that those import, like `any.proto`. They are in every release of `protoc`, for any platform:

```sh
curl -L --create-dirs -o build/protoc.zip \
  https://github.com/protocolbuffers/protobuf/releases/download/v37.1/protoc-37.1-linux-x86_64.zip
unzip -qo build/protoc.zip 'include/*' -d build
```

Running the tests
-----------------

Generate the classes. Do this again after changing the parser or the generator:

```sh
protos=build/node_modules/protobuf-conformance/include
raku -I../lib ../bin/protoc-raku generate --output=build/lib --replace \
  --path=$protos --path=build/include \
  $protos/conformance/conformance.proto $protos/google/protobuf/test_messages_proto3.proto
```

Run the tests:

```sh
build/node_modules/.bin/conformance_test_runner --maximum_edition PROTO3 \
  --enforce_recommended --output_dir build/ ./testee.raku
```

The results have two parts, and everything in the second one (the text format) is skipped:

    CONFORMANCE SUITE PASSED: 714 successes, 2175 skipped, 0 expected failures, 0 unexpected failures.
    CONFORMANCE SUITE PASSED: 0 successes, 445 skipped, 0 expected failures, 0 unexpected failures.

Look at the number of successes too, since skipped tests also count as `PASSED`.

If there are failures, their names are in `build/failing_tests.txt`. To run one of them, add `--test` and its name.

