#!/usr/bin/env raku

use lib $?FILE.IO.resolve.parent.sibling('lib'), $?FILE.IO.resolve.parent.child('build/lib');
use Proto::Conformance::Conformance;
use Proto::Google::Protobuf::TestMessagesProto3;

sub respond($request) {
  # The first request asks for tests that should fail; the runner has --failure_list for that.
  return :protobuf-payload(FailureSet.new.encode) if $request.message-type eq 'conformance.FailureSet';

  return :skipped("no support for { $request.message-type }")
    unless $request.message-type eq 'protobuf_test_messages.proto3.TestAllTypesProto3';
  return :skipped('only the binary format is supported')
    unless $request.protobuf-payload.defined and $request.requested-output-format == PROTOBUF;

  my $message = try TestAllTypesProto3.decode: $request.protobuf-payload;
  return :parse-error(~$!) without $message;
  my $payload = try $message.encode;
  return :serialize-error(~$!) without $payload;
  :protobuf-payload($payload)
}

# Before each message is its length, in 4 bytes
while $*IN.read(4) -> $length {
  my $request = ConformanceRequest.decode: $*IN.read: $length.read-uint32: 0, LittleEndian;
  my $response = ConformanceResponse.new( |respond $request ).encode;
  $*OUT.write: buf8.new.write-uint32( 0, $response.elems, LittleEndian ) ~ $response;
  $*OUT.flush;
}

=begin pod

=head1 Conformance tests

This runs Google's
L<conformance tests|https://github.com/protocolbuffers/protobuf/tree/main/conformance>.
The test runner starts C<testee.raku> and sends it messages.  C<testee.raku> decodes them, encodes them again, and
sends them back to be checked.

Only the proto3 binary format is tested.  Tests for JSON, the text format and proto2 are skipped.

=head2 Setup

These need C<npm>, C<curl> and C<unzip>, on Linux or macOS.  Run them in this directory; everything goes into C<build>.

Get the test runner and its protos:

=begin code :lang<sh>
npm install --prefix build protobuf-conformance@37.0.0
=end code

Get the protos that those import, like C<any.proto>.  They are in every release of C<protoc>, for any platform:

=begin code :lang<sh>
curl -L --create-dirs -o build/protoc.zip \
  https://github.com/protocolbuffers/protobuf/releases/download/v37.1/protoc-37.1-linux-x86_64.zip
unzip -qo build/protoc.zip 'include/*' -d build
=end code

=head2 Running the tests

Generate the classes.  Do this again after changing the parser or the generator:

=begin code :lang<sh>
protos=build/node_modules/protobuf-conformance/include
raku -I../lib ../bin/protoc-raku generate --output=build/lib --replace \
  --path=$protos --path=build/include \
  $protos/conformance/conformance.proto $protos/google/protobuf/test_messages_proto3.proto
=end code

Run the tests:

=begin code :lang<sh>
build/node_modules/.bin/conformance_test_runner --maximum_edition PROTO3 \
  --enforce_recommended --output_dir build/ ./testee.raku
=end code

The results have two parts, and everything in the second one (the text format) is skipped:

=begin code
CONFORMANCE SUITE PASSED: 714 successes, 2175 skipped, 0 expected failures, 0 unexpected failures.
CONFORMANCE SUITE PASSED: 0 successes, 445 skipped, 0 expected failures, 0 unexpected failures.
=end code

Look at the number of successes too, since skipped tests also count as C<PASSED>.

If there are failures, their names are in C<build/failing_tests.txt>.  To run one of them, add C<--test> and its name.

=end pod
