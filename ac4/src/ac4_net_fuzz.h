// Testing only, see ac4_net_fuzz.cpp.
#pragma once

#include <cstdint>

#include <rex/ppc.h>

// A message another player sent, on its way to its reader: damages some of them, and remembers it.
void Ac4FuzzReceived(uint8_t* message, uint32_t size, uint32_t type, uint32_t port, uint32_t reader);
// Answers "is there a message" with one nobody sent, made of one that was. False: not this time.
bool Ac4FuzzForge(PPCContext& ctx, uint8_t* base, uint32_t stream, uint32_t port, uint32_t message, uint32_t size);
