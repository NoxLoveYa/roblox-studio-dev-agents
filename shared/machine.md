Tools and scripts you write or run use the whole machine: independent work in parallel processes (CPU cores - 2, a
`--jobs` flag), never threads for CPU-bound Python; numpy before loops; the GPU where the tool already has one
(Blender's GPU device). Independent check runs start together, never queued one behind another. Heavy jobs (big
builds, exports, renders) go through the machine's queue when it has one (OpenChamber `heavy.cjs wait`, then
`claim`). One Blender, Blockbench or Studio instance does one thing at a time. The project's own rule (its AGENTS.md
or docs) wins where it says more.
