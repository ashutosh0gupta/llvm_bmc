-- When C /= 0, X can be below 0.25: only the other side said T > 1.
-- expected: FAILED
-- unwind: 1

package body Range_merge_neg is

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

   X, T : Float32;
   C    : Counter;

   procedure Run is
   begin
      X := nondet_float;
      Ignore := assume (X >= 0.0 and X <= 4.0);
      C := nondet_counter;
      if C = 0 then
         T := X * 2.0;
         Ignore := assume (T > 1.0);
      end if;
      pragma Assert (X >= 0.25);
   end Run;

end Range_merge_neg;
