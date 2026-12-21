-- The RateTest rate selection in one file: scale and limit the readings of
-- two sensor packages, compare them on 3 axes, keep a ring buffer of the
-- differences and pick a package. Cut down from Preprocess, FirstDiff,
-- SecondDiff and LS_Rates_Main.
--
-- Unlike the original on its own, the readings and the ring buffer position
-- can be any valid value, not just 0. Samples sets the size of the problem
-- (the original keeps 50).
-- expected: SUCCESSFUL

package body Big3_Rates is

   type Float32 is digits 6;
   type Unsigned_16 is mod 2 ** 16;

   pragma Warnings (Off, "*8-bit Ada Boolean*");
   function assume (B : Boolean) return Boolean;
   pragma Import (C, assume, "assume");
   function nondet_float return Float32;
   pragma Import (C, nondet_float, "__VERIFIER_nondet_float");
   function nondet_short return Short_Integer;
   pragma Import (C, nondet_short, "__VERIFIER_nondet_short");
   Ignore : Boolean;

   Samples : constant := 10;

   type S16_Vec is array (Unsigned_16 range 1 .. 3) of Short_Integer;
   type U16_Vec is array (Unsigned_16 range 1 .. 3) of Unsigned_16;
   type F32_Vec is array (Unsigned_16 range 1 .. 3) of Float32;
   type F32_Store is array (Unsigned_16 range 1 .. 3,
                            Unsigned_16 range 1 .. Samples) of Float32;

   Factor : constant F32_Vec := (2.98e-04, 2.98e-04, 2.98e-04);

   Raw_Rate1, Raw_Rate2      : S16_Vec;
   RefRate, OutputRate       : F32_Vec;
   Comp_Rate1, Comp_Rate2    : F32_Vec;
   Diff, Diff1, Diff2        : F32_Vec;
   AccDiff, AccDiff1         : F32_Vec;
   AccDiff2, MaxSecDiff      : F32_Vec;
   DiffStore, Diff1Store     : F32_Store;
   Diff2Store                : F32_Store;
   SecDiffCount, ErrorCount  : U16_Vec;
   ChosenPackage, FirstBound : U16_Vec;

   function Limit (Rate : Float32) return Float32 is
   begin
      if Rate > 5.0 then
         return 5.0;
      elsif Rate < -5.0 then
         return -5.0;
      end if;
      return Rate;
   end Limit;

   procedure Preprocess is
   begin
      for I in Unsigned_16 range 1 .. 3 loop
         Comp_Rate1 (I) := Limit (Float32 (Raw_Rate1 (I)) * Factor (I));
         Comp_Rate2 (I) := Limit (Float32 (Raw_Rate2 (I)) * Factor (I));
      end loop;
   end Preprocess;

   procedure FirstDiff is
   begin
      for I in Unsigned_16 range 1 .. 3 loop
         FirstBound (I) := 0;
         Diff (I)  := Comp_Rate1 (I) - Comp_Rate2 (I);
         Diff1 (I) := Comp_Rate1 (I) - RefRate (I);
         Diff2 (I) := Comp_Rate2 (I) - RefRate (I);

         if abs Diff (I) > 3.0 then
            FirstBound (I) := 16#0100#;
            if abs Diff1 (I) > abs Diff2 (I) then
               ChosenPackage (I) := 2;
            else
               ChosenPackage (I) := 1;
            end if;
         end if;
      end loop;
   end FirstDiff;

   procedure SecondDiff is
      DiffAbsolute : Float32;
      Temp         : Unsigned_16;
   begin
      for I in Unsigned_16 range 1 .. 3 loop
         if FirstBound (I) = 0 then
            SecDiffCount (I) := SecDiffCount (I) + 1;
            if SecDiffCount (I) > Samples then
               SecDiffCount (I) := 1;
            end if;
            Temp := SecDiffCount (I);

            AccDiff (I) := AccDiff (I) + Diff (I) - DiffStore (I, Temp);
            DiffStore (I, Temp) := Diff (I);

            DiffAbsolute := abs AccDiff (I);
            if DiffAbsolute > MaxSecDiff (I) then
               MaxSecDiff (I) := DiffAbsolute;
            end if;

            AccDiff1 (I) := AccDiff1 (I) + Diff1 (I) - Diff1Store (I, Temp);
            Diff1Store (I, Temp) := Diff1 (I);
            AccDiff2 (I) := AccDiff2 (I) + Diff2 (I) - Diff2Store (I, Temp);
            Diff2Store (I, Temp) := Diff2 (I);

            if DiffAbsolute > 10.0 then
               ErrorCount (I) := ErrorCount (I) + 1;
               if abs AccDiff1 (I) > abs AccDiff2 (I) then
                  ChosenPackage (I) := 2;
               else
                  ChosenPackage (I) := 1;
               end if;
            else
               ErrorCount (I) := 0;
            end if;
         end if;
      end loop;
   end SecondDiff;

   procedure Run is
   begin
      for I in Unsigned_16 range 1 .. 3 loop
         Raw_Rate1 (I)    := nondet_short;
         Raw_Rate2 (I)    := nondet_short;
         RefRate (I)      := nondet_float;
         AccDiff (I)      := nondet_float;
         AccDiff1 (I)     := 0.0;
         AccDiff2 (I)     := 0.0;
         MaxSecDiff (I)   := 0.0;
         ErrorCount (I)   := 0;
         SecDiffCount (I) := Unsigned_16 (nondet_short);
         Ignore := assume (SecDiffCount (I) <= Samples);
         Ignore := assume (abs RefRate (I) <= 5.0 and abs AccDiff (I) <= 30.0);
         ChosenPackage (I) := 1;
      end loop;

      Preprocess;
      FirstDiff;
      SecondDiff;

      for I in Unsigned_16 range 1 .. 3 loop
         if ChosenPackage (I) = 1 then
            OutputRate (I) := Comp_Rate1 (I) * 1.745329e-02;
         else
            OutputRate (I) := Comp_Rate2 (I) * 1.745329e-02;
         end if;

         pragma Assert (SecDiffCount (I) <= Samples);
         pragma Assert (ChosenPackage (I) in 1 .. 2);
         pragma Assert (MaxSecDiff (I) <= 36.1);
         pragma Assert (abs OutputRate (I) <= 0.0873);
      end loop;
   end Run;

end Big3_Rates;
