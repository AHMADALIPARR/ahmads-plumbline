module muse_f90_kernel_mod
  implicit none
  private
  integer, parameter, public :: dp = 8
  integer, parameter, public :: sp = 4
  integer, parameter, public :: i4 = 4
  integer, parameter, public :: nlanes = 32
  integer, parameter, public :: ndim = 128
  integer, parameter, public :: nblocks = 4
  integer, parameter, public :: npairs = 16
  integer, parameter, public :: nvocab = 8
  integer(i4), parameter, public :: trans_table(nvocab, nvocab) = reshape((/ &
    3_i4, 4_i4, 5_i4, 6_i4, 7_i4, 8_i4, 1_i4, 2_i4, &
    4_i4, 5_i4, 6_i4, 7_i4, 8_i4, 1_i4, 2_i4, 3_i4, &
    5_i4, 6_i4, 7_i4, 8_i4, 1_i4, 2_i4, 3_i4, 4_i4, &
    6_i4, 7_i4, 8_i4, 1_i4, 2_i4, 3_i4, 4_i4, 5_i4, &
    7_i4, 8_i4, 1_i4, 2_i4, 3_i4, 4_i4, 5_i4, 6_i4, &
    8_i4, 1_i4, 2_i4, 3_i4, 4_i4, 5_i4, 6_i4, 7_i4, &
    1_i4, 2_i4, 3_i4, 4_i4, 5_i4, 6_i4, 7_i4, 8_i4, &
    2_i4, 3_i4, 4_i4, 5_i4, 6_i4, 7_i4, 8_i4, 1_i4 /), (/ nvocab, nvocab /))
  public :: trit_from_code
  public :: elem_scale
  public :: pack_ternary_block
  public :: unpack_ternary_block
  public :: decode_scale_bits
  public :: encode_scale_bits
  public :: pack_q4_block
  public :: unpack_q4_block
  public :: dot32
  public :: rope_rotate_32
  public :: argmax32
  public :: next_token_fn
  public :: symbolic_reduce
contains
  elemental pure function trit_from_code(code) result(val)
    integer(i4), intent(in) :: code
    real(dp) :: val
    val = real(code - 1_i4, dp)
  end function trit_from_code
  elemental pure function elem_scale(val, scale) result(out)
    real(dp), intent(in) :: val, scale
    real(dp) :: out
    out = val * scale
  end function elem_scale
  pure subroutine pack_ternary_block(vals, packed)
    real(dp), intent(in) :: vals(nlanes)
    integer(i4), intent(out) :: packed(2)
    integer(i4) :: lane, word, shift, code
    packed = 0_i4
    do lane = 1, nlanes
      code = int(vals(lane), i4) + 1_i4
      word = (lane - 1) / 16 + 1
      shift = 2 * mod(lane - 1, 16)
      packed(word) = ior(packed(word), ishft(code, shift))
    end do
  end subroutine pack_ternary_block
  pure subroutine unpack_ternary_block(packed, vals)
    integer(i4), intent(in) :: packed(2)
    real(dp), intent(out) :: vals(nlanes)
    integer(i4) :: lane, word, shift, code
    do lane = 1, nlanes
      word = (lane - 1) / 16 + 1
      shift = 2 * mod(lane - 1, 16)
      code = iand(ishft(packed(word), -shift), 3_i4)
      vals(lane) = trit_from_code(code)
    end do
  end subroutine unpack_ternary_block
  pure function decode_scale_bits(bits) result(scale)
    integer(i4), intent(in) :: bits
    real(dp) :: scale
    real(sp) :: tmp4
    tmp4 = transfer(bits, 1.0_sp)
    scale = real(tmp4, dp)
  end function decode_scale_bits
  pure function encode_scale_bits(scale) result(bits)
    real(dp), intent(in) :: scale
    integer(i4) :: bits
    real(sp) :: tmp4
    tmp4 = real(scale, sp)
    bits = transfer(tmp4, 0_i4)
  end function encode_scale_bits
  pure subroutine pack_q4_block(vals, scale, packed, scale_bits)
    real(dp), intent(in) :: vals(nlanes), scale
    integer(i4), intent(out) :: packed(4), scale_bits
    integer(i4) :: lane, word, shift, nib
    packed = 0_i4
    scale_bits = encode_scale_bits(scale)
    do lane = 1, nlanes
      nib = int(vals(lane) / scale, i4) + 8_i4
      word = (lane - 1) / 8 + 1
      shift = 4 * mod(lane - 1, 8)
      packed(word) = ior(packed(word), ishft(nib, shift))
    end do
  end subroutine pack_q4_block
  pure subroutine unpack_q4_block(packed, scale_bits, vals)
    integer(i4), intent(in) :: packed(4), scale_bits
    real(dp), intent(out) :: vals(nlanes)
    real(dp) :: scale
    integer(i4) :: lane, word, shift, nib
    scale = decode_scale_bits(scale_bits)
    do lane = 1, nlanes
      word = (lane - 1) / 8 + 1
      shift = 4 * mod(lane - 1, 8)
      nib = ibits(packed(word), shift, 4)
      vals(lane) = elem_scale(real(nib, dp) - 8.0_dp, scale)
    end do
  end subroutine unpack_q4_block
  pure function dot32(a, b) result(s)
    real(dp), intent(in) :: a(nlanes), b(nlanes)
    real(dp) :: s
    integer(i4) :: lane
    s = 0.0_dp
    do lane = 1, nlanes
      s = s + a(lane) * b(lane)
    end do
  end function dot32
  pure subroutine rope_rotate_32(vec_in, angles, vec_out)
    real(dp), intent(in) :: vec_in(nlanes), angles(npairs)
    real(dp), intent(out) :: vec_out(nlanes)
    integer(i4) :: k, i1, i2
    real(dp) :: c, s
    do k = 1, npairs
      i1 = 2 * k - 1
      i2 = 2 * k
      c = cos(angles(k))
      s = sin(angles(k))
      vec_out(i1) = vec_in(i1) * c - vec_in(i2) * s
      vec_out(i2) = vec_in(i1) * s + vec_in(i2) * c
    end do
  end subroutine rope_rotate_32
  pure function argmax32(vals) result(idx)
    real(dp), intent(in) :: vals(nlanes)
    integer(i4) :: idx, lane
    real(dp) :: best
    best = vals(1)
    idx = 1_i4
    do lane = 2, nlanes
      if (vals(lane) > best) then
        best = vals(lane)
        idx = lane
      end if
    end do
  end function argmax32
  pure function next_token_fn(cur_token, idx) result(nxt)
    integer(i4), intent(in) :: cur_token, idx
    integer(i4) :: nxt
    nxt = trans_table(mod(cur_token - 1_i4, nvocab) + 1_i4, &
      mod(idx - 1_i4, nvocab) + 1_i4)
  end function next_token_fn
  pure subroutine symbolic_reduce(block_vals, rule, reduced, token_out, state_out)
    real(dp), intent(in) :: block_vals(nlanes)
    integer(i4), intent(in) :: rule
    real(dp), intent(out) :: reduced
    integer(i4), intent(out) :: token_out, state_out
    integer(i4) :: idx
    idx = argmax32(block_vals)
    select case (rule)
    case (0_i4)
      reduced = sum(block_vals)
      state_out = 0_i4
      token_out = 1_i4
    case (1_i4)
      reduced = dot32(block_vals, block_vals)
      state_out = 1_i4
      token_out = next_token_fn(1_i4, idx)
    case (2_i4)
      reduced = maxval(block_vals)
      state_out = 2_i4
      token_out = next_token_fn(2_i4, idx)
    case default
      reduced = 0.0_dp
      state_out = 3_i4
      token_out = next_token_fn(3_i4, idx)
    end select
  end subroutine symbolic_reduce
end module muse_f90_kernel_mod
program muse_f90_verify
  use muse_f90_kernel_mod
  implicit none
  integer(i4) :: row, col, blk, lane, i, k
  integer(i4) :: packed_tern(2), packed_q4(4), scale_bits_tmp
  integer(i4) :: arg_idx, next_tok, state_out, rule_loop
  real(dp) :: x(ndim), y_tern(ndim), y_tern_ref(ndim)
  real(dp) :: y_q4(ndim), y_q4_ref(ndim)
  real(dp) :: w_tern_ref(ndim, ndim), w_q4_ref(ndim, ndim)
  real(dp) :: block_x(nlanes), block_w(nlanes), block_w_ref(nlanes)
  real(dp) :: block_rope(nlanes), block_rope_ref(nlanes), angles(npairs)
  real(dp) :: scale_q4, l2_tern, l2_q4, l2_rope, l2_total
  real(dp) :: max_tern, max_q4, max_rope, max_total, resid
  real(dp) :: reduced, reduced_ref, c_rope, s_rope
  scale_q4 = 0.5_dp
  do i = 1, ndim
    x(i) = 0.25_dp * real(mod(i, 5_i4) - 2_i4, dp)
  end do
  do row = 1, ndim
    do col = 1, ndim
      w_tern_ref(row, col) = real(mod(row + col, 3_i4) - 1_i4, dp)
      w_q4_ref(row, col) = (real(mod(row + 2_i4 * col, 16_i4), dp) - 8.0_dp) * scale_q4
    end do
  end do
  do row = 1, ndim
    y_tern(row) = 0.0_dp
    y_tern_ref(row) = 0.0_dp
    y_q4(row) = 0.0_dp
    y_q4_ref(row) = 0.0_dp
    do blk = 1, nblocks
      do lane = 1, nlanes
        col = (blk - 1) * nlanes + lane
        block_x(lane) = x(col)
        block_w_ref(lane) = w_tern_ref(row, col)
      end do
      call pack_ternary_block(block_w_ref, packed_tern)
      call unpack_ternary_block(packed_tern, block_w)
      y_tern(row) = y_tern(row) + dot32(block_w, block_x)
      y_tern_ref(row) = y_tern_ref(row) + dot32(block_w_ref, block_x)
      do lane = 1, nlanes
        col = (blk - 1) * nlanes + lane
        block_w_ref(lane) = w_q4_ref(row, col)
      end do
      call pack_q4_block(block_w_ref, scale_q4, packed_q4, scale_bits_tmp)
      call unpack_q4_block(packed_q4, scale_bits_tmp, block_w)
      y_q4(row) = y_q4(row) + dot32(block_w, block_x)
      y_q4_ref(row) = y_q4_ref(row) + dot32(block_w_ref, block_x)
    end do
  end do
  do k = 1, npairs
    angles(k) = 0.125_dp * real(k, dp)
  end do
  do lane = 1, nlanes
    block_x(lane) = x(lane)
  end do
  call rope_rotate_32(block_x, angles, block_rope)
  do k = 1, npairs
    c_rope = cos(angles(k))
    s_rope = sin(angles(k))
    block_rope_ref(2 * k - 1) = block_x(2 * k - 1) * c_rope - block_x(2 * k) * s_rope
    block_rope_ref(2 * k) = block_x(2 * k - 1) * s_rope + block_x(2 * k) * c_rope
  end do
  arg_idx = argmax32(block_x)
  next_tok = next_token_fn(1_i4, arg_idx)
  do rule_loop = 0, 2
    call symbolic_reduce(block_x, rule_loop, reduced, next_tok, state_out)
    if (rule_loop == 0_i4) then
      reduced_ref = sum(block_x)
    else if (rule_loop == 1_i4) then
      reduced_ref = dot32(block_x, block_x)
    else
      reduced_ref = maxval(block_x)
    end if
    if (abs(reduced - reduced_ref) > 1.0d-12) then
      print *, "symbolic_reduce mismatch rule=", rule_loop
      stop 1
    end if
    print *, "rule=", rule_loop, "reduced=", reduced, "state=", state_out, "next_token=", next_tok
  end do
  l2_tern = sqrt(sum((y_tern - y_tern_ref) ** 2))
  max_tern = maxval(abs(y_tern - y_tern_ref))
  l2_q4 = sqrt(sum((y_q4 - y_q4_ref) ** 2))
  max_q4 = maxval(abs(y_q4 - y_q4_ref))
  l2_rope = sqrt(sum((block_rope - block_rope_ref) ** 2))
  max_rope = maxval(abs(block_rope - block_rope_ref))
  l2_total = sqrt(l2_tern ** 2 + l2_q4 ** 2 + l2_rope ** 2)
  max_total = max(max_tern, max_q4, max_rope)
  resid = max_total
  print *, "ndim=", ndim, "nlanes=", nlanes, "nblocks=", nblocks
  print *, "l2_tern=", l2_tern, "max_tern=", max_tern
  print *, "l2_q4=", l2_q4, "max_q4=", max_q4
  print *, "l2_rope=", l2_rope, "max_rope=", max_rope
  print *, "l2_total=", l2_total, "max_total=", max_total
  print *, "argmax_block_x=", arg_idx, "next_token=", next_tok
  print *, "y_tern(1)=", y_tern(1), "y_tern_ref(1)=", y_tern_ref(1)
  print *, "y_q4(1)=", y_q4(1), "y_q4_ref(1)=", y_q4_ref(1)
  if (resid > 1.0d-12 .or. l2_total > 1.0d-12) then
    print *, "FAIL resid exceeds 1.0d-12"
    stop 1
  end if
  print *, "PASS muse_f90_verify residual within 1.0d-12"
end program muse_f90_verify
