with library;

package body Lookup is

Type LookupTable is array (short_integer range 1..60) of float32;

-- Lookup tables for first stage - atmospheric phase
   
   Distance		     : LookupTable :=
(21.43,   113.56,   132.92,   146.82,   164.73,   201.98,
247.01,   300.24,   352.56,   413.57,   485.62,   561.34,
650.73,   742.09,   813.61,   842.61,   953.45,   1072.48,
1201.66,   1342.78,   1493.13,   1650.91,   1820.50,   2000.53,
2184.86,   2383.43,   2801.67,   3252.70,   3740.28,   4253.66,
4792.77,   5362.37,   5952.67,   6562.78,   7202.88,   7861.82,
8536.56,   9225.67,   9931.89,   10652.36,   11394.93,   12149.85,
12925.56,   13729.17,   14550.24,   15398.77,   16715.13,   18101.92,
19554.22,   21082.70,   22685.30,   24368.81,   26132.72,   27980.81,
29902.74,   31913.43,   34005.86,   36176.74,   40728.32,   45462.84);

   DirCosL		     : LookupTable :=
   (0.00000000,   -0.50203807,   -0.50203808,   -0.11715044,   -0.10812243,   -0.09715249,
-0.08614045,   -0.07413890,   -0.06281886,   -0.05075518,   -0.03826827,   -0.02624223,
-0.01462041,   -0.00451208,   -0.00033716,   0.00000000,   0.00000000,   0.00000000,
0.00000000,   0.00000000,   0.00000000,   0.00000000,   0.00000000,   0.00000000,
0.00000000,   0.00000000,   -0.1716335,   -0.09271137,   0.03391319,   0.08612364,
0.05891027,   0.06182093,   0.06052922,   0.07583168,   0.10699029,   0.13993866,
0.19542569,   0.20156007,   0.15987875,   0.21066498,   0.14981000,   0.09174582,
-0.00806815,   -0.07096028,   -0.07053558,   -0.10008104,   -0.05901325,   0.01296867,
0.04079132,   0.03761843,   0.01841009,   0.01872791,   0.00368532,   0.01765901,
0.01162017,   0.00958931,   0.00170253,   -0.02594684,   -0.00590131,   0.00278280);

   DirCosM		     : LookupTable :=
(0.00000000,   0.85626730,   0.86006730,   0.21014123,   0.21033805,   0.22060330,
0.22107737,   0.23014958,   0.22810530,   0.22964332,   0.22974649,   0.24021117,
0.24022948,   0.23716794,   0.97846172,   1.00000000,   1.00000000,   1.00000000,
1.00000000,   1.00000000,   1.00000000,   1.00000000,   1.00000000,   1.00000000,
1.00000000,   1.00000000,   0.99012354,   0.98526724,   1.00000000,   0.99100409,
0.99924842,   1.00000000,   0.99915882,   1.00000000,   0.98919876,   0.99105488,
0.97991441,   0.98109301,   0.98926047,   0.98003744,   0.99019026,   1.00000000,
0.99897184,   0.98996648,   1.00000000,   0.98991705,   1.00000000,   0.99892540,
0.99906792,   1.00000000,   0.99876937,   0.99967034,   1.00000000,   0.99897935,
0.99896446,   0.99768294,   1.00000000,   0.99908361,   0.99997326,   1.00000000);

   DirCosN		     : LookupTable :=
(-1.00000000,   0.00000000,   0.00000000,   0.96987848,   0.96967478,   0.96937404,
0.96957404,   0.96977404,   0.96887478,   0.96997404,   0.97017404,   0.96977404,
0.97017478,   0.97047696,   0.18916933,   0.00000000,   0.00000000,   0.00000000,
0.00000000,   0.00000000,   0.00000000,   0.00000000,   0.00000000,   0.00000000,
0.00000000,   0.00000000,   0.00150055,   0.00402227,   0.00440833,   0.00309636,
0.00160456,   0.00034987,   -0.00080428,   -0.00205476,   -0.00348771,   -0.00570159,
-0.00859193,   -0.01192292,   -0.01598056,   -0.02070623,   -0.02397212,   -0.02658622,
-0.02796057,   -0.02692475,   -0.02498764,   -0.02271214,   -0.02047346,   -0.02018417,
-0.02053349,   -0.01982888,   -0.01971189,   -0.02160098,   -0.02152372,   -0.02302535,
-0.02275416,   -0.02312603,   -0.02296917,   -0.02302321,   -0.02196570,   -0.02195043);

   RotAngle		     : LookupTable :=
(0.00000000,   0.00021904,   0.00020395,   0.00079128,   0.00069356,   0.00059752,
0.00055028,   0.00047969,   0.00042966,   0.00039020,   0.00035029,   0.00031287,
0.00029027,   0.00025980,   0.00006275,   0.00003045,   0.00002800,   0.00002612,
0.00002427,   0.00002341,   0.00001981,   0.00002047,   0.00002008,   0.00001655,
0.00001703,   0.00001619,   0.00001798,   0.00001922,   0.00002010,   0.00001915,
0.00001919,   0.00001703,   0.00001517,   0.00001408,   0.00001307,   0.00001304,
0.00001293,   0.00001406,   0.00001409,   0.00001507,   0.00001398,   0.00001409,
0.00001404,   0.00001408,   0.00001399,   0.00001395,   0.00001195,   0.00000952,
0.00000931,   0.00000839,   0.00000772,   0.00000701,   0.00000641,   0.00000583,
0.00000528,   0.00000482,   0.00000461,   0.00000396,   0.00000353,   0.00000340);

   CmdQuaternion1		     : LookupTable :=
(0.35966268,   0.35926268,   0.36016500,   0.36043029,   0.34218825,   0.31962023,
0.30138306,   0.28010017,   0.24989518,   0.23019199,   0.19321448,   0.17948689,
0.16013350,   0.12977879,   0.12008231,   0.11179665,   0.11281575,   0.11201366,
0.11055027,   0.11026574,   0.10492997,   0.10360309,   0.10132502,   0.10131589,
0.09812561,   0.09498427,   0.08924852,   0.08614304,   0.08011804,   0.07294699,
0.06702105,   0.06040577,   0.05396647,   0.04792684,   0.04293969,   0.03801468,
0.03301509,   0.02694466,   0.02203301,   0.01602747,   0.00950154,   0.00309852,
-0.00342689,   -0.01028465,   -0.01802243,   -0.02540499,   -0.03802920,   -0.04901766,
-0.05695861,   -0.06602053,   -0.07396959,   -0.08193239,   -0.08976728,   -0.09696455,
-0.10402903,   -0.10985805,   -0.12016677,   -0.12389111,   -0.13629920,   -0.14564271);

   CmdQuaternion2		     : LookupTable :=
(-0.18701620,   -0.18702620,   -0.19019323,   -0.19200971,   -0.18581071,   -0.17497628,
-0.16399368,   -0.14973501,   -0.13964256,   -0.12943863,   -0.11932582,   -0.11030667,
-0.09758384,   -0.09016006,   -0.08047417,   -0.08082058,   -0.08325937,   -0.08503719,
-0.08693415,   -0.09027009,   -0.09350510,   -0.09501904,   -0.09716200,   -0.10000383,
-0.10192462,   -0.10501429,   -0.11062008,   -0.11825471,   -0.12465439,   -0.12957698,
-0.14060926,   -0.14815080,   -0.15623015,   -0.15994909,   -0.16820395,   -0.17478635,
-0.18028386,   -0.18575357,   -0.19402502,   -0.20131545,   -0.21050103,   -0.21699528,
-0.22685694,   -0.23349622,   -0.24205259,   -0.24924885,   -0.26333063,   -0.28130990,
-0.28701234,   -0.29789749,   -0.30671744,   -0.31872430,   -0.32473102,   -0.33301067,
-0.33978918,   -0.34843997,   -0.35502742,   -0.35987155,   -0.36927937,   -0.38487614);

   CmdQuaternion3		     : LookupTable :=
(0.59022731,   0.59022731,   0.59003357,   0.58989964,   0.58838012,   0.59127964,
0.60010801,   0.60397188,   0.60795792,   0.61204279,   0.62044317,   0.62016575,
0.62179724,   0.62473436,   0.62629893,   0.62653402,   0.62691516,   0.62768938,
0.62795672,   0.62881713,   0.62896064,   0.62959322,   0.62989290,   0.63030163,
0.63059145,   0.63102434,   0.63156729,   0.63120401,   0.63127923,   0.63229587,
0.63401785,   0.63501887,   0.63602601,   0.63702032,   0.63804681,   0.63901357,
0.64018362,   0.64148010,   0.64314027,   0.64460155,   0.64613358,   0.64801828,
0.64840299,   0.64809806,   0.64699139,   0.64597646,   0.64397971,   0.64280171,
0.64197879,   0.64160236,   0.64090228,   0.64016366,   0.64008590,   0.63801262,
0.63701558,   0.63559398,   0.63450162,   0.63319231,   0.62980007,   0.62620301);

   CmdQuaternion4		     : LookupTable :=
(0.69837828,   0.69837828,   0.69902730,   0.69930431,   0.70497589,   0.71502293,
0.71989728,   0.72961109,   0.74018728,   0.74496954,   0.74960233,   0.75593087,
0.76102121,   0.76402013,   0.76603370,   0.76602409,   0.76560123,   0.76532006,
0.76497527,   0.76469218,   0.76439768,   0.76395078,   0.76379447,   0.76350177,
0.76294068,   0.76301719,   0.76198508,   0.76209010,   0.76150330,   0.76000902,
0.75805996,   0.75592198,   0.75429681,   0.75260274,   0.74965127,   0.74901884,
0.74639659,   0.74359245,   0.73965572,   0.73739624,   0.73370160,   0.73029078,
0.72726964,   0.72480158,   0.72270173,   0.72024923,   0.71671021,   0.71276013,
0.70877018,   0.70429804,   0.69990047,   0.69575015,   0.69169281,   0.68801672,
0.68401793,   0.67927125,   0.67675329,   0.67319539,   0.66690162,   0.66050235);

	procedure Output_Lookup (Distance_Current : in float32; Quaternion_Out : out Math.Quaternion) is

	    AngleIncr               : float32;
	    Quaternion_Incr         : Math.Quaternion;
	    Present : boolean;
	
	  begin
	
	    -- If index outside valid range, retain previous values of commands
	  
		if (Distance_Current < Distance(1) or else Distance_Current > Distance(60)) then
		  Quaternion_Out := Quaternion_Prev;
	
		else
	
	          Present := False;
	
	          while not(Present) loop
	
	            if ((Distance_Current >= Distance(IterationCount)) and then (Distance_Current < Distance(IterationCount+1))) then
	            
	               -- Compute increments
	            
	               AngleIncr := RotAngle(IterationCount) * Distance_Incr;
	               
	               Quaternion_Incr(1) := Library.Cosine(AngleIncr);	               
	               Quaternion_Incr(2) := DirCosL(IterationCount) * Library.Sine(AngleIncr);
	               Quaternion_Incr(3) := DirCosM(IterationCount) * Library.Sine(AngleIncr);
	               Quaternion_Incr(4) := DirCosN(IterationCount) * Library.Sine(AngleIncr);
	
	               Math.Normalise(Quaternion_Incr);
	
	               Math.Multiply(Quaternion_Prev, Quaternion_Incr, Quaternion_Out);
	               
	               Present := True;
	
	             else
	             
	               -- Modify index
	             
	               if (Distance_Current < Distance(IterationCount)) then
	                      IterationCount := IterationCount-1;
	               else
	                      IterationCount := IterationCount+1;
	               end if;
	               
	               Distance_Incr := Distance_Current - Distance(IterationCount);
	               
	               Quaternion_Prev(1)  := CmdQuaternion1(IterationCount);
	               Quaternion_Prev(2)  := CmdQuaternion2(IterationCount);
	               Quaternion_Prev(3)  := CmdQuaternion3(IterationCount);
	               Quaternion_Prev(4)  := CmdQuaternion4(IterationCount);
	               
	            end if;
	
	          end loop;
	
	      -- Update previous values    
	          
		  Quaternion_Prev := Quaternion_Out;
	
		end if;
	
    end Output_Lookup;

   -- Checks added for verification. The code above is unchanged.

   pragma Warnings (Off, "*8-bit Ada Boolean*");
   function Assume (B : Boolean) return Boolean;
   pragma Import (C, Assume, "assume");
   function Nondet_Short return Short_Integer;
   pragma Import (C, Nondet_Short, "__VERIFIER_nondet_short");
   function Nondet_Float return Float32;
   pragma Import (C, Nondet_Float, "__VERIFIER_nondet_float");
   Ignore : Boolean;

   -- As in flight: on row K, the altitude within one row of it, and the
   -- quaternion and increment as they were when row K was entered.
   procedure Start_Near_Row (K : out Short_Integer; Alt : out Float32) is
   begin
      K := Nondet_Short;
      Alt := Nondet_Float;
      Ignore := Assume (K in 2 .. 58);
      Ignore := Assume (Alt >= Distance (K - 1) and Alt < Distance (K + 2));
      IterationCount := K;
      Distance_Incr := Nondet_Float;
      Ignore := Assume (Distance_Incr >= 0.0 and
                        Distance_Incr <= Distance (K + 1) - Distance (K));
      Quaternion_Prev := (CmdQuaternion1 (K), CmdQuaternion2 (K),
                          CmdQuaternion3 (K), CmdQuaternion4 (K));
   end Start_Near_Row;

   -- The search stops on the row that holds the altitude, at most one away.
   procedure Check_Row is
      K   : Short_Integer;
      Alt : Float32;
      Q   : Math.Quaternion;
   begin
      Start_Near_Row (K, Alt);
      Output_Lookup (Alt, Q);
      pragma Assert (IterationCount - K in -1 .. 1);
      pragma Assert (Alt >= Distance (IterationCount) and
                     Alt < Distance (IterationCount + 1));
   end Check_Row;

   -- Turning the attitude keeps its length: the output is as long as the
   -- table quaternion it started from (those are not all unit, row 6 is
   -- 0.9968 long).
   procedure Check_Unit is
      K    : Short_Integer;
      Alt  : Float32;
      Q    : Math.Quaternion;
      S, R : Float32;
   begin
      Start_Near_Row (K, Alt);
      Output_Lookup (Alt, Q);
      S := Q (1) * Q (1) + Q (2) * Q (2) + Q (3) * Q (3) + Q (4) * Q (4);
      R := CmdQuaternion1 (IterationCount) * CmdQuaternion1 (IterationCount) +
           CmdQuaternion2 (IterationCount) * CmdQuaternion2 (IterationCount) +
           CmdQuaternion3 (IterationCount) * CmdQuaternion3 (IterationCount) +
           CmdQuaternion4 (IterationCount) * CmdQuaternion4 (IterationCount);
      pragma Assert (abs (S - R) <= 2.0E-6);
   end Check_Unit;

   -- At exactly the top row's altitude the search reads Distance (61).
   procedure Check_Last_Row is
      Q : Math.Quaternion;
   begin
      IterationCount := 59;
      Distance_Incr := 0.0;
      Quaternion_Prev := (CmdQuaternion1 (59), CmdQuaternion2 (59),
                          CmdQuaternion3 (59), CmdQuaternion4 (59));
      Output_Lookup (Distance (60), Q);
   end Check_Last_Row;

end Lookup;
