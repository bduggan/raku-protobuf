class Protobuf::Service {
  has $.name;
  has @.endpoints;

  method dump { ( "service $!name", |@!endpoints».dump».indent(2) ).join: "\n" }
}
class Protobuf::Endpoint {
  has $.name;
  # each is a message, or a name if it is not defined here
  has $.request is rw;
  has $.response is rw;
  has Bool $.takes-stream = False;
  has Bool $.returns-stream = False;

  method dump {
    my $takes = "{ 'stream ' if $!takes-stream }$!request";
    my $returns = "{ 'stream ' if $!returns-stream }$!response";
    "$!name ($takes) returns ($returns)"
  }
}
class Protobuf::Enum {
  has $.name;
  has $.full-name is rw;  # with the package and any outer messages
  has @.values;  # name => number, in order; numbers can repeat

  method Str { $!name }
  method dump { ( "enum $!name", |@!values.map: { "  { .key } = { .value }" } ).join: "\n" }
}
class Protobuf::Message {
  has $.name;
  has $.full-name is rw;
  has @.fields;    # includes those in maps and oneofs
  has @.messages;  # nested
  has @.enums;
  method Str { $!name }

  #| This message, and all of those inside it
  method nested { self, |@!messages.map: |*.nested }

  method dump {
    ( "message $!name", |( |@!enums, |@!messages, |@!fields )».dump».indent(2) ).join: "\n"
  }
}
class Protobuf::Field {
  has $.name;
  has $.number;
  # A message, an enum or a string: the name of a scalar, or of a type not defined here.
  # For a map, this is the type of the values.
  has $.type is rw;
  has $.key-type;  # only for maps
  has $.oneof;     # name of the oneof it is in
  has %.options;   # as written, e.g. json_name => '"id"'
  has Bool $.repeated = False;
  has Bool $.optional = False;

  method dump {
    my $type = self.is-map ?? "map<$!key-type, $!type>" !! ~$!type;
    ( "$!number:", ( 'repeated' if $!repeated ), ( 'optional' if $!optional ), $type, $!name,
      ( "(oneof $_)" with $!oneof ) ).join: ' '
  }

  method is-map { $!key-type.defined }

  #| Undefined unless the option is there
  method packed { %!options<packed>:exists ?? %!options<packed> eq 'true' !! Bool }
}
