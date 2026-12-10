import { Path } from '@kikiutils/shared/classes/path';

// Downstream, kit sits at scripts/kit.
export const scriptsDir = new Path(import.meta.dir, '..', '..', '..');

export const projectDir = scriptsDir.parent;
