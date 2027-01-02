# Repaired Janet Native Binding build from the user's supplied CMakeLists.
# Parent defines the actual qualified native target; validation executes.
if(NOT TARGET bob_quantum)
  message(FATAL_ERROR "bob_quantum target must be defined before janet subdirectory")
endif()
if(NOT TARGET bh_numerics)
  message(FATAL_ERROR "bh_numerics target must be defined before janet subdirectory")
endif()
find_program(JANET_EXECUTABLE NAMES janet REQUIRED)
find_program(COQC_EXECUTABLE NAMES coqc REQUIRED)
add_custom_target(janet_bindings ALL
  COMMAND "${JANET_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/bob-smoke.janet" "$<TARGET_FILE:bob_quantum>"
  COMMAND "${JANET_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/bh-smoke.janet" "$<TARGET_FILE:bh_numerics>" "${CMAKE_CURRENT_BINARY_DIR}/Emitted.v"
  COMMAND "${COQC_EXECUTABLE}" "${CMAKE_CURRENT_BINARY_DIR}/Emitted.v"
  DEPENDS bob_quantum bh_numerics
  WORKING_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}"
  VERBATIM
  COMMENT "Executing repaired Janet entry points and checking emitted Coq"
)
install(FILES
  bob_quantum.janet
  bh_arrays.janet
  DESTINATION share/bob_quantum/janet
)
file(WRITE "${CMAKE_CURRENT_BINARY_DIR}/../BINDINGS_SUMMARY.txt"
  "Janet: bob_quantum.janet (bounded native reference compatibility)\n"
  "Janet: bh_arrays.janet (array model with runtime contracts + Coq emission)\n"
  "Installed to: share/bob_quantum/janet\n"
)
