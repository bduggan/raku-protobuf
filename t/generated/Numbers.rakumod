# Generated from numbers.proto by protoc-raku.  Changes will be overwritten.
use Protobuf::Object;
unit module Proto::Numbers;

class Single {...}
class Several {...}
class Maybe {...}
class Maps {...}

class Single does Protobuf::Object is export {
  has int32 $.int32 is rw is field(1) = 0;
  has int64 $.int64 is rw is field(2) = 0;
  has uint32 $.uint32 is rw is field(3) = 0;
  has uint64 $.uint64 is rw is field(4) = 0;
  has int32 $.sint32 is rw is field(5, :sint32) = 0;
  has int64 $.sint64 is rw is field(6, :sint64) = 0;
  has uint32 $.fixed32 is rw is field(7, :fixed32) = 0;
  has uint64 $.fixed64 is rw is field(8, :fixed64) = 0;
  has int32 $.sfixed32 is rw is field(9, :sfixed32) = 0;
  has int64 $.sfixed64 is rw is field(10, :sfixed64) = 0;
  has num32 $.float is rw is field(11) = 0e0;
  has num64 $.double is rw is field(12) = 0e0;
}

class Several does Protobuf::Object is export {
  has int32 @.int32 is field(1);
  has int64 @.int64 is field(2);
  has uint32 @.uint32 is field(3);
  has Int @.uint64 is field(4, :uint64);
  has int32 @.sint32 is field(5, :sint32);
  has int64 @.sint64 is field(6, :sint64);
  has uint32 @.fixed32 is field(7, :fixed32);
  has Int @.fixed64 is field(8, :fixed64);
  has int32 @.sfixed32 is field(9, :sfixed32);
  has int64 @.sfixed64 is field(10, :sfixed64);
  has num32 @.float is field(11);
  has num64 @.double is field(12);
}

class Maybe does Protobuf::Object is export {
  has Int $.int32 is rw is field(1, :optional, :int32);
  has Int $.int64 is rw is field(2, :optional, :int64);
  has Int $.uint32 is rw is field(3, :optional, :uint32);
  has Int $.uint64 is rw is field(4, :optional, :uint64);
  has Int $.sint32 is rw is field(5, :optional, :sint32);
  has Int $.sint64 is rw is field(6, :optional, :sint64);
  has Int $.fixed32 is rw is field(7, :optional, :fixed32);
  has Int $.fixed64 is rw is field(8, :optional, :fixed64);
  has Int $.sfixed32 is rw is field(9, :optional, :sfixed32);
  has Int $.sfixed64 is rw is field(10, :optional, :sfixed64);
  has Real $.float is rw is field(11, :optional, :float);
  has Real $.double is rw is field(12, :optional, :double);
}

class Maps does Protobuf::Object is export {
  has Int %.int32{Int} is field(1, :int32, :key<int32>);
  has Int %.int64{Int} is field(2, :int64, :key<int64>);
  has Int %.uint32{Int} is field(3, :uint32, :key<uint32>);
  has Int %.uint64{Int} is field(4, :uint64, :key<uint64>);
  has Int %.sint32{Int} is field(5, :sint32, :key<sint32>);
  has Int %.sint64{Int} is field(6, :sint64, :key<sint64>);
  has Int %.fixed32{Int} is field(7, :fixed32, :key<fixed32>);
  has Int %.fixed64{Int} is field(8, :fixed64, :key<fixed64>);
  has Int %.sfixed32{Int} is field(9, :sfixed32, :key<sfixed32>);
  has Int %.sfixed64{Int} is field(10, :sfixed64, :key<sfixed64>);
  has Real %.float{Str} is field(11, :float);
  has Real %.double{Str} is field(12, :double);
}
