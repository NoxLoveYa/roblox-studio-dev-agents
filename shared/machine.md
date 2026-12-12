Tools and scripts you write or run use the whole machine: independent work in parallel processes (CPU cores - 2, a
`--jobs` flag), never threads for CPU-bound Python; numpy before loops; the GPU where the tool already has one
(Blender's GPU device). One Blender, Blockbench or Studio instance does one thing at a time. The project's own rule
(its AGENTS.md or docs) wins where it says more.
