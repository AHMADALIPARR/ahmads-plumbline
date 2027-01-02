Require Import ZArith List InstructionCheckpoint.
Import ListNotations.
Open Scope Z_scope.
Definition program : list Instruction :=
  [[(0%nat,2);(1%nat,3);(2%nat,4)];
   [(3%nat,20);(3%nat,-15);(4%nat,7)];
   [(0%nat,6);(2%nat,-8);(4%nat,1)]].
