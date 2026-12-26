class Protobuf::Service {
  has $.name;
  has @.endpoints;
}
class Protobuf::Endpoint {
  has $.name;
  # each is a message, or a name if it is not defined here
  has $.request is rw;
  has $.response is rw;
}
class Protobuf::Enum {
  has $.name;
  has $.full-name is rw;  # with the package and any outer messages
  has @.values;  # name => number, in order; numbers can repeat

  #| The number for a name; numbers are left alone
  multi method number-of(Int $n) { $n }
  multi method number-of($name) {
    .value with @!values.first( *.key eq $name ) // die "$!name has no value named $name"
  }

  #| The first name for a number, or just the number if it has no name
  method name-of($n) { @!values.first( *.value == $n ).?key // $n }

  method Str { $!name }
}
class Protobuf::Message {
  has $.name;
  has $.full-name is rw;
  has @.fields;    # includes those in maps and oneofs
  has @.messages;  # nested
  has @.enums;
  has %!by-name = @!fields.map: { .name => $_ };
  has %!by-number = @!fields.map: { .number => $_ };
  has @!in-order = @!fields.sort: *.number;

  method field-named($name) { %!by-name{ $name } }
  method field-numbered($n) { %!by-number{ $n } }
  method in-order { @!in-order }

  method Str { $!name }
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

  method is-map { $!key-type.defined }

  #| Is "not set" different from having the default value?
  method has-presence { $!optional || $!oneof.defined || $!type ~~ Protobuf::Message }

  #| Undefined unless the option is there
  method packed { %!options<packed>:exists ?? %!options<packed> eq 'true' !! Bool }
}
