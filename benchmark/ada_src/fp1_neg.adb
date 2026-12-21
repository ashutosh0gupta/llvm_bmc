-- Wrong on purpose: the lower limit is missing.
-- expected: FAILED

procedure Fp1_Neg is

   type Float32 is digits 6;

   function nondet return Short_Integer;
   pragma Import (C, nondet, "__VERIFIER_nondet_short");

   Factor : constant Float32 := 2.98e-04;
   Rate   : Float32;

begin
   Rate := Float32 (nondet) * Factor;
   if Rate > 5.0 then
      Rate := 5.0;
   end if;
   pragma Assert (Rate >= -5.0 and Rate <= 5.0);
end Fp1_Neg;
