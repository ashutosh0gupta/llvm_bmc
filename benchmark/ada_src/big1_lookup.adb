-- The Guid-test lookup in one file: Lookup, plus the parts of Math and
-- Library it calls. The tables are the first 20 rows of the ISRO ones.
--
-- Unlike the original on its own, the state starts out valid: the counter is
-- on a real row and the altitude is at most one row away from it, so the
-- search ends within 2 steps. Rows sets the size of the problem.
-- expected: SUCCESSFUL

with Ada.Numerics.Generic_Elementary_Functions;

package body Big1_Lookup is

   type Float32 is digits 6;

   pragma Warnings (Off, "*8-bit Ada Boolean*");
   function assume (B : Boolean) return Boolean;
   pragma Import (C, assume, "assume");
   function nondet_float return Float32;
   pragma Import (C, nondet_float, "__VERIFIER_nondet_float");
   function nondet_short return Short_Integer;
   pragma Import (C, nondet_short, "__VERIFIER_nondet_short");
   Ignore : Boolean;

   Rows : constant := 20;

   type Lookup_Table is array (Short_Integer range 1 .. Rows) of Float32;
   type Quaternion is array (Short_Integer range 1 .. 4) of Float32;

   Distance : Lookup_Table :=
     (21.43, 113.56, 132.92, 146.82, 164.73,
      201.98, 247.01, 300.24, 352.56, 413.57,
      485.62, 561.34, 650.73, 742.09, 813.61,
      842.61, 953.45, 1072.48, 1201.66, 1342.78);

   RotAngle : Lookup_Table :=
     (0.00000000, 0.00021904, 0.00020395, 0.00079128, 0.00069356,
      0.00059752, 0.00055028, 0.00047969, 0.00042966, 0.00039020,
      0.00035029, 0.00031287, 0.00029027, 0.00025980, 0.00006275,
      0.00003045, 0.00002800, 0.00002612, 0.00002427, 0.00002341);

   DirCosL : Lookup_Table :=
     (0.00000000, -0.50203807, -0.50203808, -0.11715044, -0.10812243,
      -0.09715249, -0.08614045, -0.07413890, -0.06281886, -0.05075518,
      -0.03826827, -0.02624223, -0.01462041, -0.00451208, -0.00033716,
      0.00000000, 0.00000000, 0.00000000, 0.00000000, 0.00000000);

   DirCosM : Lookup_Table :=
     (0.00000000, 0.85626730, 0.86006730, 0.21014123, 0.21033805,
      0.22060330, 0.22107737, 0.23014958, 0.22810530, 0.22964332,
      0.22974649, 0.24021117, 0.24022948, 0.23716794, 0.97846172,
      1.00000000, 1.00000000, 1.00000000, 1.00000000, 1.00000000);

   DirCosN : Lookup_Table :=
     (-1.00000000, 0.00000000, 0.00000000, 0.96987848, 0.96967478,
      0.96937404, 0.96957404, 0.96977404, 0.96887478, 0.96997404,
      0.97017404, 0.96977404, 0.97017478, 0.97047696, 0.18916933,
      0.00000000, 0.00000000, 0.00000000, 0.00000000, 0.00000000);

   CmdQuaternion1 : Lookup_Table :=
     (0.35966268, 0.35926268, 0.36016500, 0.36043029, 0.34218825,
      0.31962023, 0.30138306, 0.28010017, 0.24989518, 0.23019199,
      0.19321448, 0.17948689, 0.16013350, 0.12977879, 0.12008231,
      0.11179665, 0.11281575, 0.11201366, 0.11055027, 0.11026574);

   CmdQuaternion2 : Lookup_Table :=
     (-0.18701620, -0.18702620, -0.19019323, -0.19200971, -0.18581071,
      -0.17497628, -0.16399368, -0.14973501, -0.13964256, -0.12943863,
      -0.11932582, -0.11030667, -0.09758384, -0.09016006, -0.08047417,
      -0.08082058, -0.08325937, -0.08503719, -0.08693415, -0.09027009);

   CmdQuaternion3 : Lookup_Table :=
     (0.59022731, 0.59022731, 0.59003357, 0.58989964, 0.58838012,
      0.59127964, 0.60010801, 0.60397188, 0.60795792, 0.61204279,
      0.62044317, 0.62016575, 0.62179724, 0.62473436, 0.62629893,
      0.62653402, 0.62691516, 0.62768938, 0.62795672, 0.62881713);

   CmdQuaternion4 : Lookup_Table :=
     (0.69837828, 0.69837828, 0.69902730, 0.69930431, 0.70497589,
      0.71502293, 0.71989728, 0.72961109, 0.74018728, 0.74496954,
      0.74960233, 0.75593087, 0.76102121, 0.76402013, 0.76603370,
      0.76602409, 0.76560123, 0.76532006, 0.76497527, 0.76469218);

   Quaternion_Prev : Quaternion;
   Distance_Incr   : Float32;
   IterationCount  : Short_Integer;

   function Sine (Value : Float32) return Float32 is
      package Fun is new Ada.Numerics.Generic_Elementary_Functions (Float32);
   begin
      return Fun.Sin (Value);
   end Sine;

   function Cosine (Value : Float32) return Float32 is
      package Fun is new Ada.Numerics.Generic_Elementary_Functions (Float32);
   begin
      return Fun.Cos (Value);
   end Cosine;

   function SquareRoot (Value : Float32) return Float32 is
      package Fun is new Ada.Numerics.Generic_Elementary_Functions (Float32);
   begin
      return Fun.Sqrt (Value);
   end SquareRoot;

   procedure Normalise (Q : in out Quaternion) is
      TempN : Float32;
   begin
      TempN := SquareRoot (Q (1) * Q (1) + Q (2) * Q (2)
                         + Q (3) * Q (3) + Q (4) * Q (4));
      Q (1) := Q (1) / TempN;
      Q (2) := Q (2) / TempN;
      Q (3) := Q (3) / TempN;
      Q (4) := Q (4) / TempN;
   end Normalise;

   procedure Multiply (Q1, Q2 : in Quaternion; Q3 : out Quaternion) is
   begin
      Q3 (1) := -Q2 (2) * Q1 (2) - Q2 (3) * Q1 (3) - Q2 (4) * Q1 (4) + Q2 (1) * Q1 (1);
      Q3 (2) :=  Q2 (1) * Q1 (2) + Q2 (4) * Q1 (3) - Q2 (3) * Q1 (4) + Q2 (2) * Q1 (1);
      Q3 (3) := -Q2 (4) * Q1 (2) + Q2 (1) * Q1 (3) + Q2 (2) * Q1 (4) + Q2 (3) * Q1 (1);
      Q3 (4) :=  Q2 (3) * Q1 (2) - Q2 (2) * Q1 (3) + Q2 (1) * Q1 (4) + Q2 (4) * Q1 (1);
   end Multiply;

   procedure Output_Lookup (Distance_Current : in Float32;
                            Quaternion_Out   : out Quaternion) is
      AngleIncr       : Float32;
      Quaternion_Incr : Quaternion;
      Present         : Boolean;
   begin
      -- outside the table, keep the previous command
      if Distance_Current < Distance (1) or else Distance_Current > Distance (Rows) then
         Quaternion_Out := Quaternion_Prev;
      else
         Present := False;
         while not Present loop
            if Distance_Current >= Distance (IterationCount)
              and then Distance_Current < Distance (IterationCount + 1)
            then
               AngleIncr := RotAngle (IterationCount) * Distance_Incr;

               Quaternion_Incr (1) := Cosine (AngleIncr);
               Quaternion_Incr (2) := DirCosL (IterationCount) * Sine (AngleIncr);
               Quaternion_Incr (3) := DirCosM (IterationCount) * Sine (AngleIncr);
               Quaternion_Incr (4) := DirCosN (IterationCount) * Sine (AngleIncr);

               Normalise (Quaternion_Incr);
               Multiply (Quaternion_Prev, Quaternion_Incr, Quaternion_Out);
               Present := True;
            else
               if Distance_Current < Distance (IterationCount) then
                  IterationCount := IterationCount - 1;
               else
                  IterationCount := IterationCount + 1;
               end if;

               Distance_Incr := Distance_Current - Distance (IterationCount);
               Quaternion_Prev (1) := CmdQuaternion1 (IterationCount);
               Quaternion_Prev (2) := CmdQuaternion2 (IterationCount);
               Quaternion_Prev (3) := CmdQuaternion3 (IterationCount);
               Quaternion_Prev (4) := CmdQuaternion4 (IterationCount);
            end if;
         end loop;
         Quaternion_Prev := Quaternion_Out;
      end if;
   end Output_Lookup;

   procedure Run is
      Altitude  : Float32;
      Q_Out     : Quaternion;
      Start_Row : Short_Integer;
   begin
      Start_Row := nondet_short;
      Altitude  := nondet_float;
      Ignore := assume (Start_Row in 2 .. Rows - 2);
      Ignore := assume (Altitude >= Distance (Start_Row - 1)
                        and Altitude < Distance (Start_Row + 2));

      IterationCount  := Start_Row;
      Distance_Incr   := 0.0;
      Quaternion_Prev := (0.3601, -0.1903, 0.6051, 0.7012);

      Output_Lookup (Altitude, Q_Out);

      pragma Assert (IterationCount in 1 .. Rows - 1);
      pragma Assert (IterationCount - Start_Row in -1 .. 1);
      pragma Assert (Altitude >= Distance (IterationCount));
   end Run;

end Big1_Lookup;
