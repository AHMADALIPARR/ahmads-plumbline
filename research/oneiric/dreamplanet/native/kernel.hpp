// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
#pragma once
#include <cstdint>
#include <string>
namespace dream {
std::int64_t gf_mul(std::int64_t a,std::int64_t b);
std::string gf_table();
std::int64_t gf_batch_checksum(std::int64_t repeats);
std::string ca_trace(std::int64_t scenario);
std::string vm_trace(std::int64_t image);
std::int64_t authority_probe();
int scenario_count();
}
