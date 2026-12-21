; ModuleID = 'examples/ada_fixed/gcd.ll'
source_filename = "examples/ada_fixed/gcd.ll"
target datalayout = "e-m:e-p270:32:32-p271:32:32-p272:64:64-i64:64-i128:128-f80:128-n8:16:32:64-S128"
target triple = "x86_64-pc-linux-gnu"

; Function Attrs: uwtable
define dso_local void @_ada_gcd() #0 {
entry:
  %ignore = alloca i8, align 1
  %0 = call i16 @gcd__gcd1(i16 18, i16 27)
  %1 = icmp eq i16 %0, 9
  %2 = zext i1 %1 to i8
  %3 = call i8 @assert(i8 %2)
  store i8 %3, ptr %ignore, align 1, !tbaa !3
  %4 = call i16 @gcd__gcd1(i16 312, i16 2142)
  %5 = icmp eq i16 %4, 6
  %6 = zext i1 %5 to i8
  %7 = call i8 @assert(i8 %6)
  store i8 %7, ptr %ignore, align 1, !tbaa !3
  %8 = call i16 @gcd__gcd1(i16 61, i16 53)
  %9 = icmp eq i16 %8, 1
  %10 = zext i1 %9 to i8
  %11 = call i8 @assert(i8 %10)
  store i8 %11, ptr %ignore, align 1, !tbaa !3
  %12 = call i16 @gcd__gcd1(i16 98, i16 868)
  %13 = icmp eq i16 %12, 14
  %14 = zext i1 %13 to i8
  %15 = call i8 @assert(i8 %14)
  store i8 %15, ptr %ignore, align 1, !tbaa !3
  ret void
}

; Function Attrs: uwtable
define internal i16 @gcd__gcd1(i16 %m, i16 %n) #0 {
entry:
  %0 = icmp eq i16 %n, 0
  br i1 %0, label %1, label %2

1:                                                ; preds = %entry
  ret i16 %m

2:                                                ; preds = %entry
  %3 = icmp eq i16 %n, -1
  br i1 %3, label %9, label %7

4:                                                ; No predecessors!
  ret i16 undef

i.e.phi:                                          ; preds = %7, %9
  %5 = phi i16 [ 0, %9 ], [ %8, %7 ]
  %6 = call i16 @gcd__gcd1(i16 %n, i16 %5)
  ret i16 %6

7:                                                ; preds = %2
  %8 = srem i16 %m, %n
  br label %i.e.phi

9:                                                ; preds = %2
  br label %i.e.phi
}

; Function Attrs: uwtable
declare i8 @assert(i8) #0

attributes #0 = { uwtable "target-cpu"="x86-64" }

!llvm.module.flags = !{!0, !1, !2}

!0 = !{i32 8, !"PIC Level", i32 2}
!1 = !{i32 7, !"PIE Level", i32 2}
!2 = !{i32 7, !"uwtable", i32 2}
!3 = !{!4, !4, i64 0, i64 1}
!4 = !{!5, i64 1, !"boolean#T0"}
!5 = !{!6, i64 1, !"boolean#TN"}
!6 = !{!"Ada Root"}
