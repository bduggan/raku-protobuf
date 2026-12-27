use Protobuf::Parser;

my $proto = q:to/PROTO/;
syntax = "proto3";
package music;
message Album {
  Track t = 1;
}
message Track {
  string name = 1;
}
PROTO

my $p = Protobuf::Parser.new;
my $def = $p.parse-proto($proto);
say $def.^name;               # Protobuf::Definition
say $def.messages[0].^name;   # Protobuf::Message
