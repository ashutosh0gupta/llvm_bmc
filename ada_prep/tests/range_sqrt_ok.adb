-- Sqrt is correctly rounded, so Sqrt (4.0) is exactly 2.0 and no more.
-- expected: SUCCESSFUL
-- unwind: 1

with Ada.Numerics.Generic_Elementary_Functions;

package body Range_sqrt_ok is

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
      Ignore := assume (X >= 0.0 and X <= 4.0);
      Y := Fun.Sqrt (X);
      pragma Assert (Y <= 2.0);
   end Run;

end Range_sqrt_ok;
