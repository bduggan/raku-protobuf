use Protobuf::Parser;
use Protobuf::Generator;

my $str = q:to/PROTO/;
  syntax = "proto3";
  package music;
  message Album {
    string name = 1;
    repeated Track tracks = 2;

  }
  message Track {
    string name = 1;
  }
  PROTO

my $p = Protobuf::Parser.new;
my $def = $p.parse-proto: $str;

my $g = Protobuf::Generator.new(definition => $def, prefix => "Proto");

$g.write: dir => 'protolib', :replace;

# generates
#   protolib
#     └── Proto
#         └── Music.rakumod

my $code = q:to/RAKU/;
use lib 'protolib';
use Proto::Music;

my $album = Proto::Music::Album.new:
  name => "White Album",
  tracks => [
    Proto::Music::Track.new( name => "Back in the USSR" ),
    Proto::Music::Track.new( name => "Dear Prudence" )
  ];

my $bootleg = $album.decode(  $album.encode );
say $bootleg.tracks[1].name; # Dear Prudence

RAKU

$code.EVAL;
