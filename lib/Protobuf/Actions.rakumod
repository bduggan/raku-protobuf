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
  method Str { $!name }
}
class Protobuf::Message {
  has $.name;
  has $.full-name is rw;
  has @.fields;    # includes those in maps and oneofs
  has @.messages;  # nested
  has @.enums;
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

  #| Undefined unless the option is there
  method packed { %!options<packed>:exists ?? %!options<packed> eq 'true' !! Bool }
}

class Protobuf::Definition {
  has $.package;
  has @.services;
  has @.messages;
  has @.enums;
  has %.types;  # all messages and enums, by full name

  submethod TWEAK {
    self!add-type: $_, $!package for flat @!messages, @!enums;
    self!link-types;
  }

  method !add-type($type, $scope) {
    $type.full-name = ($scope, $type.name).grep( *.defined ).join: '.';
    %!types{ $type.full-name } = $type;
    return unless $type ~~ Protobuf::Message;
    self!add-type: $_, $type.full-name for flat $type.messages, $type.enums;
  }

  # Types can be used before they are defined, so this waits for all of them.
  method !link-types {
    for %!types.values.grep( Protobuf::Message ) -> $message {
      .type = self.find-type( .type, $message.full-name ) // .type for $message.fields;
    }
    for @!services.map: |*.endpoints {
      .request = self.find-type( .request, $!package ) // .request;
      .response = self.find-type( .response, $!package ) // .response;
    }
  }

  #| Look for a name in a scope like "package.Outer.Inner", then in the ones around it
  method find-type($name, $scope = $!package) {
    return %!types{ $name.substr: 1 } if $name.starts-with: '.';
    my @scope = .split: '.' with $scope;
    my @names = (@scope.elems ... 0).map: { ( |@scope.head($_), $name ).join: '.' };
    %!types{ @names }.first: *.defined
  }
}

class Protobuf::Actions {

  method TOP($/) {
    my @things := $<proto>.made.List;
    my @services = @things.grep( * ~~ Protobuf::Service );
    my @messages = @things.grep( * ~~ Protobuf::Message );
    my @enums = @things.grep( * ~~ Protobuf::Enum );
    my $package = $<proto><package>.head.made;
    $/.make: Protobuf::Definition.new: :$package, :@services, :@messages, :@enums;
  }

  method package($/) {
    $/.make: ~$<fullIdent>
  }

  method proto($/) {
    $/.make: $<topLevelDef>.map( *.made ).grep( *.defined )
  }

  method topLevelDef($/) {
    $/.make: $<service>.made // $<message>.made // $<enum>.made
  }

  method message($/) {
    $/.make: Protobuf::Message.new: name => ~$<messageName>, |$<messageBody>.made;
  }

  method messageBody($/) {
    my @fields = flat($<field>, $<mapField>, $<oneof>).sort( *.from ).map: |*.made;
    $/.make: \( :@fields, messages => $<message>».made, enums => $<enum>».made );
  }

  method enum($/) {
    $/.make: Protobuf::Enum.new: name => ~$<enumName>, values => $<enumBody><enumField>».made;
  }

  method enumField($/) {
    my $number = $<intLit>.made;
    $/.make: ~$<ident> => $<sign> ?? -$number !! $number;
  }

  sub make-field($/, |args) {
    Protobuf::Field.new:
      type => ~$<type>,
      number => $<fieldNumber><intLit>.made,
      options => $<fieldOptions>.made // %(),
      |args;
  }

  method fieldOptions($/) {
    $/.make: %( $<fieldOption>.map: { .<optionName>.trim => .<constant>.trim } );
  }

  method field($/) {
    $/.make: make-field $/, name => ~$<fieldName>, repeated => ?$<repeated>, optional => ?$<optional>;
  }

  method mapField($/) {
    $/.make: make-field $/, name => ~$<mapName>, key-type => ~$<keyType>;
  }

  method oneofField($/) {
    $/.make: make-field $/, name => ~$<fieldName>, oneof => $*ONEOF;
  }

  method oneof($/) {
    $/.make: $<oneofField>».made;
  }

  method intLit($/) {
    $/.make: $<hexLit> ?? :16(~$<hexLit>) !! $<octalLit> ?? :8(~$<octalLit>) !! +$/;
  }

  method service($/) {
    $/.make: Protobuf::Service.new: name => ~$<serviceName>, endpoints => ($<rpc>.map(*.made).grep(*.defined))
  }

  method rpc($/) {
    $/.make: Protobuf::Endpoint.new(name => ~$<rpcName>, request => $<request>.?made, response => $<response>.?made )
  }

  method messageType($/) {
    $/.make: ~$/
  }
}
