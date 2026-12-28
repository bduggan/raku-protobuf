# A type for each way to send a number; the other types are Str, Bool and Blob
unit module Protobuf::Types;

# Native types, along with int32, int64, uint32, uint64, num32 (a float) and num64 (a double).
# They are fast and always have a value, but numbers that are too big for 32 bits wrap around.

# zigzag: small negative numbers are short
my native sint32   is export is repr<P6int> is nativesize(32) is Int { }
my native sint64   is export is repr<P6int> is nativesize(64) is Int { }

# always 4 or 8 bytes
my native fixed32  is export is repr<P6int> is nativesize(32) is unsigned is Int { }
my native fixed64  is export is repr<P6int> is nativesize(64) is unsigned is Int { }
my native sfixed32 is export is repr<P6int> is nativesize(32) is Int { }
my native sfixed64 is export is repr<P6int> is nativesize(64) is Int { }

# The same types as objects, for fields that can be unset, and for maps
subset Int32    of Int is export where -2³¹ ≤ * < 2³¹;
subset Int64    of Int is export where -2⁶³ ≤ * < 2⁶³;
subset UInt32   of Int is export where 0 ≤ * < 2³²;
subset UInt64   of Int is export where 0 ≤ * < 2⁶⁴;

subset SInt32   of Int is export where -2³¹ ≤ * < 2³¹;
subset SInt64   of Int is export where -2⁶³ ≤ * < 2⁶³;

subset Fixed32  of Int is export where 0 ≤ * < 2³²;
subset Fixed64  of Int is export where 0 ≤ * < 2⁶⁴;
subset SFixed32 of Int is export where -2³¹ ≤ * < 2³¹;
subset SFixed64 of Int is export where -2⁶³ ≤ * < 2⁶³;

subset Float    of Real is export;
subset Double   of Real is export;
