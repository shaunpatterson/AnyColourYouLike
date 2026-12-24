import AnyColourCore

/// The two pictures the feature was asked for with, as somebody would type them.
enum KnowledgeFixture {
    static let records = """
        Main: Record
        Detail: Entity
        Record#1 -> Chunk#1, Chunk#2, Chunk#3, Chunk#4, Chunk#5
        Record#2 -> Chunk#6, Chunk#7, Chunk#8, Chunk#9, Chunk#10
        Chunk#2 -> Entity#1
        Chunk#3 -> Entity#2, Entity#3, Entity#4
        Chunk#4 -> Entity#4
        Chunk#7 -> Entity#5
        Chunk#8 -> Entity#5, Entity#2, Entity#6
        Chunk#9 -> Entity#6
        Entity#1 -- Relationship -- Entity#2
        Entity#2 -- Relationship -- Entity#3
        Entity#4 -- Relationship -- Entity#6
        """

    static let relations = """
        Faded: LOB1, LOB2, LOB3
        E1 -R1-> E2
        E2 -R2-> E3
        E3 =R3=> E2
        E4 =R4=> E2
        E4 ~R5~> E1
        E1 ..> LOB2, LOB3, E4
        E2 ..> LOB1, LOB2
        E3 ..> LOB1, LOB2
        """
}
