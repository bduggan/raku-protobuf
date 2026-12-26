class Protobuf::Service {
  has $.name;
  has @.endpoints;
}
class Protobuf::Definition {
  has $.package;
  has @.services;
  has @.messages;
  has @.enums;
}
class Protobuf::Endpoint {
  has $.name;
  has $.request is rw;
  has $.response is rw;
}
class Protobuf::Enum {
  has $.name;
  has @.values;  # name => number, in order; numbers can repeat
}
class Protobuf::Message {
  has $.name;
  has @.fields;    # includes those in maps and oneofs
  has @.messages;  # nested
  has @.enums;
}
class Protobuf::Field {
  has $.name;
  has $.number;
  has $.type;      # for a map, the type of the values
  has $.key-type;  # only for maps
  has $.oneof;     # name of the oneof it is in
  has %.options;   # as written, e.g. json_name => '"id"'
  has Bool $.repeated = False;
  has Bool $.optional = False;

  method is-map { $!key-type.defined }

  #| Undefined unless the option is there
  method packed { %!options<packed>:exists ?? %!options<packed> eq 'true' !! Bool }
}

class Protobuf::Actions {

  method TOP($/) {
    my @things := $<proto>.made.List;
    my @services = @things.grep( * ~~ Protobuf::Service );
    my @messages = @things.grep( * ~~ Protobuf::Message );
    for @services -> $s {
      for $s.endpoints -> $e {
        $e.request = %*messages{ $e.request.name };
        $e.response = %*messages{ $e.response.name };
      }
    }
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
    my $name = ~$<messageName>;
    my $msg = Protobuf::Message.new: :$name, |$<messageBody>.made;
    %*messages{ $name } = $msg;
    $/.make: $msg;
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
    my $type = ~$<type>;
    Protobuf::Field.new:
      type => %*messages{ $type } // $type,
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
    $/.make: Protobuf::Message.new: name => ~$<messageName>
  }
}
