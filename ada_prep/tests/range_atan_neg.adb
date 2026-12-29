-- As range_atan_ok, but claims less than 1.5707: Arctan of a large X is above it.
-- expected: FAILED
-- unwind: 1

with Ada.Numerics.Generic_Elementary_Functions;

package body Range_atan_neg is

   type Float32 is digits 6;
   package Fun is new Ada.Numerics.Generic_Elementary_Functions (Float32);
   type Counter is mod 2**16;

   pragma Warnings (Off, "*8-bit Ada Boolean*");
   function assume (B : Boolean) return Boolean;
   pragma Import (C, assume, "assume");
   function nondet_float return Float32;
   pragma Import (C, nondet_float, "__VERIFIER_nondet_float");
   function nondet_counter return Counter;
   pragma Import (C, nondet_counter, "__VERIFIER_nondet_ushort");
   Ignore : Boolean;

   X, Y : Float32;
   C    : Counter;
   K    : Integer;

   procedure Run is
   begin
      X := nondet_float;
      Ignore := assume (X = X);
      Y := Fun.Arctan (X);
      pragma Assert (abs Y < 1.5707);
   end Run;

end Range_atan_neg;
