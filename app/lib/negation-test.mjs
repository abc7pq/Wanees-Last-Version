// Negation in visitor wording: what they do not want never drives a keyword rule.
import assert from "node:assert/strict";
import { negatesCrowd, splitNegation, withoutNegated } from "./negation.ts";

assert.deepEqual(splitNegation("ودنا بشي يونّس بس مو زحمة، وش عندك؟").negated, ["زحمة"]);
assert.deepEqual(splitNegation("لا لا، مو أكل ولا سوق، أبي شي العيال يلعبون فيه").negated, ["أكل ولا سوق"]);
assert.match(withoutNegated("لا لا، مو أكل ولا سوق، أبي شي العيال يلعبون فيه"), /أبي شي العيال يلعبون فيه/);
assert.deepEqual(splitNegation("ما أبي شي مخيف أبي شي يضحك"), { positive: "أبي شي يضحك", negated: ["شي مخيف"] }, "a new wish ends the negation");
assert.deepEqual(splitNegation("غير المحطة الجاية").negated, [], "«غير» (change) is a command, not a negation");
assert.deepEqual(splitNegation("كم سعر التلفريك؟").negated, []);
assert.equal(negatesCrowd("أبي مكان هادي بدون طوابير"), true);
assert.equal(negatesCrowd("Something fun but not crowded"), true);
assert.equal(negatesCrowd("المكان زحمة مرة"), false, "a crowd complaint is not a negation");
console.log("negation: all assertions passed");
