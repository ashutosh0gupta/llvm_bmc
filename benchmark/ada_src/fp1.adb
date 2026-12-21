-- Scales a raw sensor count and limits it to +-5, as LS_Rates does.
-- expected: SUCCESSFUL

procedure Fp1 is

   type Float32 is digits 6;

   function nondet return Short_Integer;
   pragma Import (C, nondet, "__VERIFIER_nondet_short");

   Factor : constant Float32 := 2.98e-04;
   Rate   : Float32;

begin
   Rate := Float32 (nondet) * Factor;
   pragma Assert (abs Rate < 9.8);
   if Rate > 5.0 then
      Rate := 5.0;
   elsif Rate < -5.0 then
      Rate := -5.0;
   end if;
   pragma Assert (Rate >= -5.0 and Rate <= 5.0);
end Fp1;
