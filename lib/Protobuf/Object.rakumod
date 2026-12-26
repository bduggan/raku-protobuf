use Protobuf::Codec;

#| The field number of an attribute, and how to send it
role Protobuf::Attribute {
  has $.field-number is rw;
  has %.field-options is rw;
}

#| has Str $.title is field(1);
multi sub trait_mod:<is>(Attribute $attribute, :$field!) is export {
  my ($number, *@options) = $field.list;
  $attribute does Protobuf::Attribute;
  $attribute.field-number = $number;
  $attribute.field-options = @options;
}

#| A message: its attributes can be sent and received
role Protobuf::Object {
  my $layout;  # each class has its own
  has Blob $!unknown-fields;

  method protobuf-layout { $layout //= Protobuf::Codec::Layout.new: class => ::?CLASS }

  #| Anything that was received but is not in this class; it is sent again by encode
  method unknown-fields is rw { $!unknown-fields }

  method new(*%values) {
    my %changed = self.protobuf-layout.check: %values;
    self.bless: |%values, |%changed
  }

  #| The message as bytes
  method encode { Protobuf::Codec.encode: self }

  #| Make a message from bytes
  method decode($bytes) { Protobuf::Codec.decode: self.WHAT, $bytes }
}
