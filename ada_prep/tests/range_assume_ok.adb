-- The assume bounds X itself, through abs, so X / 2 is at most 1.
-- expected: SUCCESSFUL
-- unwind: 1

package body Range_assume_ok is

   type Float32 is digits 6;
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

   procedure Run is
   begin
      X := nondet_float;
      Ignore := assume (abs X <= 2.0);
      Y := X * 0.5;
      pragma Assert (Y <= 1.0);
   end Run;

end Range_assume_ok;
