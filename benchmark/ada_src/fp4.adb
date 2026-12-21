-- Velocity change per step, (Vel - 100) / 25, as Stage2_Major computes it.
-- Just one divide, but it takes about a minute.
-- expected: SUCCESSFUL

procedure Fp4 is

   type Float32 is digits 6;

   pragma Warnings (Off, "*8-bit Ada Boolean*");
   function assume (B : Boolean) return Boolean;
   pragma Import (C, assume, "assume");
   function nondet return Float32;
   pragma Import (C, nondet, "__VERIFIER_nondet_float");
   Ignore : Boolean;

   Vel, Incr, Rate : Float32;

begin
   Vel := nondet;
   Ignore := assume (Vel >= 0.0 and Vel <= 5000.0);
   Incr := Vel - 100.0;
   Rate := Incr / 25.0;
   pragma Assert (Rate >= -4.0);
   pragma Assert (Rate <= 196.0);
end Fp4;
