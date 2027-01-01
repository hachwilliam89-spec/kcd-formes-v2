import { test } from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { empreintes, reference } from './releve-frappes.mjs'

test('La référence des frappes lue par Godot suit encore le web', () => {
    assert.deepEqual(JSON.parse(readFileSync(reference, 'utf8')), empreintes())
})
