-- X = 0.0 also holds for -0.0, and 1.0 / -0.0 is minus infinity.
-- expected: FAILED
-- unwind: 1

with Ada.Numerics.Generic_Elementary_Functions;

package body Range_zero_neg is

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
      Ignore := assume (X >= -1.0 and X <= 1.0);
      Y := 1.0;
      if X = 0.0 then
         Y := 1.0 / X;
      end if;
      pragma Assert (Y > 0.0);
   end Run;

end Range_zero_neg;
