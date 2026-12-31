# frozen_string_literal: true

# 00051 took it that every memory with an embedding had its relations. Those of which that step had
# failed had not: they count as failed from now on, and a person can have them looked for again.
class RelationsThatFailedAreNotDone < HTM::Migration
  def up
    failed = db[:step_failures].where(step: "relationships").select(:node_id)
    db[:htmseek_relations].where(node_id: failed).update(done: 0)
  end
end
