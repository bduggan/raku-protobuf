#| A type for each way to send a number; the other types are Str, Bool and Blob
unit module Protobuf::Types;

subset Int32    of Int is export where -2³¹ ≤ * < 2³¹;
subset Int64    of Int is export where -2⁶³ ≤ * < 2⁶³;
subset UInt32   of Int is export where 0 ≤ * < 2³²;
subset UInt64   of Int is export where 0 ≤ * < 2⁶⁴;

# zigzag: small negative numbers are short
subset SInt32   of Int is export where -2³¹ ≤ * < 2³¹;
subset SInt64   of Int is export where -2⁶³ ≤ * < 2⁶³;

# always 4 or 8 bytes
subset Fixed32  of Int is export where 0 ≤ * < 2³²;
subset Fixed64  of Int is export where 0 ≤ * < 2⁶⁴;
subset SFixed32 of Int is export where -2³¹ ≤ * < 2³¹;
subset SFixed64 of Int is export where -2⁶³ ≤ * < 2⁶³;

subset Float    of Real is export;
subset Double   of Real is export;
